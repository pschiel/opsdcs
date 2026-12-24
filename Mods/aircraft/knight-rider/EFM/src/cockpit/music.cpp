/*
 * cockpit/music.cpp - KITT's music player: plays audio files from the disk through Windows MCI (mp3, wav, wma), not
 * through DCS's audio engine (it cannot read mp3 and only knows sounds loaded at startup). See cockpit.h.
 *
 * A worker thread owns all MCI calls; update() (every simulation step) passes it the commands and a heartbeat. Without a
 * heartbeat for PAUSE_AFTER seconds (mission paused, no aircraft) the worker pauses the music, and resumes it with the
 * next one. release() stops it.
 *
 * In (Cockpit/Scripts/Systems/Music_Player.lua):
 *   KITT_MUSIC_REQUEST: a counter; each new value runs KITT_MUSIC_ACTION: 1 = play KITT_MUSIC_FILE (path, UTF-8),
 *   2 = stop
 *   KITT_MUSIC_VOLUME: 0..1
 * Out: KITT_MUSIC_STATE 0 = stopped, 1 = playing, 2 = the song ended, 3 = the file could not be played;
 *   KITT_MUSIC_POSITION, KITT_MUSIC_LENGTH: seconds.
 */

#include "cockpit/cockpit.h"

#include "aircraft.h"
#include "dcs/dcs.h"

#include <windows.h>
#include <mmsystem.h>

#include <atomic>
#include <chrono>
#include <condition_variable>
#include <cstdlib>
#include <mutex>
#include <string>
#include <thread>

namespace kitt::music
{
namespace
{
using Clock = std::chrono::steady_clock;

constexpr double PAUSE_AFTER = 0.3;              // s without a simulation step: paused
constexpr auto WORKER_STEP = std::chrono::milliseconds(50);
constexpr wchar_t ALIAS[] = L"kitt_music";
constexpr int PLAY = 1, STOP = 2;
enum State { STOPPED = 0, PLAYING = 1, ENDED = 2, FAILED = 3 };

const dcs::Param request_param{"KITT_MUSIC_REQUEST"};
const dcs::Param action_param{"KITT_MUSIC_ACTION"};
const dcs::Param file_param{"KITT_MUSIC_FILE"};
const dcs::Param volume_param{"KITT_MUSIC_VOLUME"};
const dcs::Param state_param{"KITT_MUSIC_STATE"};
const dcs::Param position_param{"KITT_MUSIC_POSITION"};
const dcs::Param length_param{"KITT_MUSIC_LENGTH"};

// Shared between update() and the worker
std::mutex mutex;
std::condition_variable wake;
std::thread worker;
bool running = false;          // the worker runs
int pending_action = 0;        // a command for the worker, 0 = none
std::wstring pending_file;
double volume = 1.0;
Clock::time_point heartbeat{};
std::atomic<int> state{STOPPED};
std::atomic<double> position{0.0}, length{0.0};
double last_request = -1.0;    // -1: not read yet (the first value only sets the baseline)

std::wstring widen(const char* text)
{
    const int size = MultiByteToWideChar(CP_UTF8, 0, text, -1, nullptr, 0);
    if (size <= 0) return {};
    std::wstring result(static_cast<std::size_t>(size - 1), L'\0');
    MultiByteToWideChar(CP_UTF8, 0, text, -1, result.data(), size);
    return result;
}

// Sends an MCI command; returns its text answer
std::wstring mci(const std::wstring& command, bool* ok = nullptr)
{
    wchar_t answer[128] = {};
    const MCIERROR error = mciSendStringW(command.c_str(), answer, 128, nullptr);
    if (ok) *ok = error == 0;
    return answer;
}

double mci_seconds(const wchar_t* what)
{
    const std::wstring answer = mci(std::wstring(L"status ") + ALIAS + L" " + what);
    return answer.empty() ? 0.0 : std::wcstod(answer.c_str(), nullptr) / 1000.0;
}

void set_volume(double value)
{
    const int level = static_cast<int>(1000.0 * (value < 0.0 ? 0.0 : value > 1.0 ? 1.0 : value) + 0.5);
    mci(std::wstring(L"setaudio ") + ALIAS + L" volume to " + std::to_wstring(level));
}

// The worker: all MCI calls happen here
void work()
{
    bool open = false, paused = false;
    double applied_volume = -1.0;
    std::unique_lock<std::mutex> lock(mutex);
    while (running) {
        wake.wait_for(lock, WORKER_STEP);
        if (!running) break;
        const int action = pending_action;
        const std::wstring file = pending_file;
        const double wanted_volume = volume;
        const bool alive = std::chrono::duration<double>(Clock::now() - heartbeat).count() < PAUSE_AFTER;
        pending_action = 0;
        lock.unlock();

        if (action != 0 && open) {
            mci(std::wstring(L"close ") + ALIAS);
            open = paused = false;
            state = STOPPED;
            position = length = 0.0;
        }
        if (action == STOP) state = STOPPED;
        if (action == PLAY) {
            bool ok = false;
            mci(L"open \"" + file + L"\" type mpegvideo alias " + ALIAS, &ok);
            if (ok) {
                open = true;
                mci(std::wstring(L"set ") + ALIAS + L" time format milliseconds");
                set_volume(wanted_volume);
                applied_volume = wanted_volume;
                length = mci_seconds(L"length");
                mci(std::wstring(L"play ") + ALIAS, &ok);
            }
            state = ok ? PLAYING : FAILED;
            dcs::log(aircraft::LOG_CATEGORY, "music: %s %ls", ok ? "play" : "cannot play", file.c_str());
        }
        if (open) {
            if (wanted_volume != applied_volume) {
                set_volume(wanted_volume);
                applied_volume = wanted_volume;
            }
            // Pause while the simulation does not run, resume with it
            if (!alive && !paused && state == PLAYING) {
                mci(std::wstring(L"pause ") + ALIAS);
                paused = true;
            } else if (alive && paused) {
                mci(std::wstring(L"resume ") + ALIAS);
                paused = false;
            }
            position = mci_seconds(L"position");
            if (!paused && state == PLAYING && mci(std::wstring(L"status ") + ALIAS + L" mode") == L"stopped") {
                mci(std::wstring(L"close ") + ALIAS);
                open = false;
                state = ENDED;
            }
        }
        lock.lock();
    }
    if (open) mci(std::wstring(L"close ") + ALIAS);
}

void start_worker()
{
    if (worker.joinable()) return;
    running = true;
    heartbeat = Clock::now();
    worker = std::thread(work);
}
}

void update()
{
    const double request = request_param.get(-1.0);
    const bool pressed = last_request >= 0.0 && request != last_request;
    if (request_param.handle()) last_request = request;
    char file[1024] = {};
    if (pressed) file_param.get(file, sizeof(file));
    {
        std::lock_guard<std::mutex> lock(mutex);
        heartbeat = Clock::now();
        volume = volume_param.get(1.0);
        if (pressed) {
            pending_action = static_cast<int>(action_param.get(0.0) + 0.5);
            pending_file = widen(file);
        }
    }
    if (pressed) {
        start_worker();
        wake.notify_one();
    }
    state_param.set(state.load());
    position_param.set(position.load());
    length_param.set(length.load());
}

void reset()
{
    last_request = -1.0;
    stop();
}

void stop()
{
    {
        std::lock_guard<std::mutex> lock(mutex);
        if (!worker.joinable()) return;
        pending_action = STOP;
    }
    wake.notify_one();
}

void release()
{
    {
        std::lock_guard<std::mutex> lock(mutex);
        running = false;
    }
    wake.notify_one();
    if (worker.joinable()) worker.join();
    state = STOPPED;
    position = length = 0.0;
}
}
