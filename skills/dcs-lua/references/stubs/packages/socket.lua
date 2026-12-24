---@meta
------------------------------------------------------------------------------
--- Module: `require("socket")`
--- Source: `$DCS_GAME_ROOT/LuaSocket/socket.lua`
------------------------------------------------------------------------------

---@class socket
---@field BLOCKSIZE number
---@field dns table
---@field sinkt table
---@field sourcet table
socket = {}

---LuaSocket TCP object (master, client, or server).
---@class SocketTcp
local SocketTcp = {}
---@return SocketTcp? client, string? err
function SocketTcp:accept() end
---@param address string
---@param port integer
---@return integer? ok, string? err
function SocketTcp:bind(address, port) end
---@param backlog? integer
---@return integer? ok, string? err
function SocketTcp:listen(backlog) end
---@param address string
---@param port integer
---@return integer? ok, string? err
function SocketTcp:connect(address, port) end
---@param pattern? "*l"|"*a"|integer default "*l"
---@param prefix? string
---@return string? data, string? err, string? partial
function SocketTcp:receive(pattern, prefix) end
---@param data string
---@param i? integer
---@param j? integer
---@return integer? last, string? err, integer? lastSent
function SocketTcp:send(data, i, j) end
---@param value number? seconds; 0 = non-blocking; nil = blocking
---@param mode? "b"|"t"
function SocketTcp:settimeout(value, mode) end
---@param option string
---@param value? any
function SocketTcp:setoption(option, value) end
---@return string? address, integer? port
function SocketTcp:getpeername() end
---@return string? address, integer? port
function SocketTcp:getsockname() end
---@param mode? "both"|"send"|"receive"
function SocketTcp:shutdown(mode) end
function SocketTcp:close() end

---LuaSocket UDP object.
---@class SocketUdp
local SocketUdp = {}
---@param address string
---@param port integer
---@return integer? ok, string? err
function SocketUdp:setpeername(address, port) end
---@param address string
---@param port integer
---@return integer? ok, string? err
function SocketUdp:setsockname(address, port) end
---@param datagram string
---@return integer? ok, string? err
function SocketUdp:send(datagram) end
---@param datagram string
---@param ip string
---@param port integer
---@return integer? ok, string? err
function SocketUdp:sendto(datagram, ip, port) end
---@param size? integer
---@return string? datagram, string? err
function SocketUdp:receive(size) end
---@param size? integer
---@return string? datagram, string? ip, integer? port
function SocketUdp:receivefrom(size) end
---@param value number? seconds; 0 = non-blocking; nil = blocking
function SocketUdp:settimeout(value) end
---@param option string
---@param value? any
function SocketUdp:setoption(option, value) end
function SocketUdp:close() end

---Creates a TCP server socket bound to address:port and listening.
---@param address string e.g. "127.0.0.1"
---@param port integer
---@param backlog? integer
---@return SocketTcp? server, string? err
function socket.bind(address, port, backlog) end

function socket.choose() end

---Creates a TCP client connected to address:port.
---@param address string
---@param port integer
---@return SocketTcp? client, string? err
function socket.connect(address, port) end

---@return number seconds since the epoch, sub-second resolution
function socket.gettime() end

function socket.newtry() end

function socket.protect() end

---@param recvt SocketTcp[]|SocketUdp[]?
---@param sendt SocketTcp[]|SocketUdp[]?
---@param timeout? number
---@return table readable, table writable, string? err
function socket.select(recvt, sendt, timeout) end

function socket.sink() end

function socket.skip() end

---@param seconds number
function socket.sleep(seconds) end

function socket.source() end

---@return SocketTcp? master, string? err
function socket.tcp() end

function socket.try() end

---@return SocketUdp? udp, string? err
function socket.udp() end
