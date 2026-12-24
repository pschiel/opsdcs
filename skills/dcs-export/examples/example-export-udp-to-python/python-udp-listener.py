# Receives the UDP telemetry sent by example-export-udp-to-python.lua and prints it.
import socket


HOST = "0.0.0.0"
PORT = 5055


def parse_packet(line: str) -> dict:
    if not line.startswith("TELEM:"):
        return {}

    out = {}
    payload = line[6:]
    for item in payload.split(","):
        if "=" not in item:
            continue
        key, value = item.split("=", 1)
        out[key] = value
    return out


def main() -> None:
    sock = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    sock.bind((HOST, PORT))
    sock.settimeout(0.5)

    print(f"Listening UDP on {HOST}:{PORT}")
    print("Ctrl+C to stop")

    try:
        while True:
            try:
                data, _ = sock.recvfrom(4096)
            except socket.timeout:
                continue
            line = data.decode("utf-8", errors="replace").strip()
            pkt = parse_packet(line)
            if not pkt:
                continue

            rpm = pkt.get("RPM", "")
            fan = pkt.get("FAN", "")
            ias = pkt.get("IAS", "")
            mach = pkt.get("MACH", "")
            jfs = pkt.get("JFS", "")
            print(f"RPM={rpm} FAN={fan} IAS={ias} MACH={mach} JFS={jfs}")
    except KeyboardInterrupt:
        pass
    finally:
        sock.close()


if __name__ == "__main__":
    main()
