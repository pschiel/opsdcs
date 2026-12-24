---@meta
------------------------------------------------------------------------------
--- VoiceChat
--- Global/module: `VoiceChat`
--- Observed environments: `sse` global and GUI consumers via `safe_require("VoiceChat")`.
------------------------------------------------------------------------------

---The voice chat singleton is a means of creating customized voice chat rooms for players to interact with each other in multiplayer.
---@class VoiceChat
VoiceChat = {}

---@param ownerPeerId any
---@param roomId any
---@param roomType any
---@param unitId any
---@param peerId any
function VoiceChat.addUser(ownerPeerId, roomId, roomType, unitId, peerId) end

---@param side any
---@param unitId any
function VoiceChat.changeSlot(side, unitId) end

---@param value any
---@param completionCallback any
function VoiceChat.changeVoiceChatOption(value, completionCallback) end

--- Creates a VoiceChat room for multiplayer interaction. (VoiceChat.Side, VoiceChat.RoomType)
---@param roomName string
---@param side number
---@param roomType number
---@return number|nil
function VoiceChat.createRoom(roomName, side, roomType) end

---@param ownerPeerId any
---@param roomId any
---@param roomType any
---@param unitId any
function VoiceChat.deleteRoom(ownerPeerId, roomId, roomType, unitId) end

---@param ownerPeerId any
---@param roomId any
---@param roomType any
---@return table
function VoiceChat.getAccessPeersList(ownerPeerId, roomId, roomType) end

---@return any
---@return any
---@return any
---@return any
function VoiceChat.getActiveRoom() end

function VoiceChat.getCurrentTransmittingRadio() end

---@param radioNumber any
---@return boolean
function VoiceChat.getEncryptionEnabled(radioNumber) end

---@return table
function VoiceChat.getIntercomData() end

---@return number
function VoiceChat.getIntercomIndication() end

---@return number
function VoiceChat.getIntercomMicMode() end

---@return number
function VoiceChat.getIntercomVolume() end

---@param radioNumber any
---@return boolean
function VoiceChat.getIsExternallyControlled(radioNumber) end

---@return boolean
function VoiceChat.getIsRadioListRequest() end

function VoiceChat.getLastTransmittingRadio() end

---@return number
function VoiceChat.getMicMode() end

---@return table
function VoiceChat.getOptions() end

---@param peerId any
---@return table
function VoiceChat.getPeerAudioState(peerId) end

---@return table
function VoiceChat.getPeersList() end

---@param radioNumber any
function VoiceChat.getRadioChannel(radioNumber) end

---@param radioNumber any
---@return number
function VoiceChat.getRadioEncryptionKey(radioNumber) end

---@param radioNumber any
---@return number
function VoiceChat.getRadioFrequency(radioNumber) end

function VoiceChat.getRadioFrequencyByUnits() end

---@param radioNumber any
---@return number
function VoiceChat.getRadioGuardReceiverFrequency(radioNumber) end

function VoiceChat.getRadioGuardReceiverModulation() end

---@param radioNumber any
---@return boolean
function VoiceChat.getRadioGuardReceiverOnOff(radioNumber) end

---@param handlerType any
---@param radioNumber any
---@param handler any
---@return number
function VoiceChat.getRadioIndication(handlerType, radioNumber, handler) end

---@return table
function VoiceChat.getRadioList() end

---@param radioNumber any
---@return number
function VoiceChat.getRadioModulation(radioNumber) end

function VoiceChat.getRadioOnOff() end

---@param radioNumber any
---@return number
function VoiceChat.getRadioPower(radioNumber) end

---@param radioNumber any
---@return boolean
function VoiceChat.getRadioSquelchOnOff(radioNumber) end

---@param radioNumber any
---@return number
function VoiceChat.getRadioVolume(radioNumber) end

---@param mode any
---@return table|nil
function VoiceChat.getRooms(mode) end

function VoiceChat.getSide() end

---@param peerId any
---@return number
function VoiceChat.getVoiceChatMode(peerId) end

---@return boolean
function VoiceChat.isInUnit() end

---@return boolean
function VoiceChat.isIntercom() end

---@param radioNumber any
---@return boolean
function VoiceChat.isRadioAvailableForTransmission(radioNumber) end

---@param ownerPeerId any
---@param roomId any
---@param roomType any
---@param unitId any
function VoiceChat.leaveRoom(ownerPeerId, roomId, roomType, unitId) end

---@param connectData any
function VoiceChat.onPeerConnect(connectData) end

---@param peerId any
function VoiceChat.onPeerDisconnect(peerId) end

---@param remotePeerId any
---@param typeState any
---@param senderState any
---@param remotePeerState any
function VoiceChat.onProcessState(remotePeerId, typeState, senderState, remotePeerState) end

---@param remotePeerId any
---@param value any
function VoiceChat.onRtcConnectionChange(remotePeerId, value) end

---@param remotePeerId any
---@param value any
function VoiceChat.onRtcFailure(remotePeerId, value) end

---@param remotePeerId any
---@param value any
function VoiceChat.onRtcSignalingChange(remotePeerId, value) end

---@param peerId any
---@param state any
function VoiceChat.peerVoiceEnable(peerId, state) end

function VoiceChat.radioEncryptionOnOff() end

---@param remotePeerId any
function VoiceChat.reconnect(remotePeerId) end

---@param ownerPeerId any
---@param roomId any
---@param roomType any
---@param unitId any
---@param peerId any
function VoiceChat.removeUser(ownerPeerId, roomId, roomType, unitId, peerId) end

---@param ownerPeerId any
---@param roomId any
---@param roomType any
---@param unitId any
function VoiceChat.setActiveRoom(ownerPeerId, roomId, roomType, unitId) end

---@param radioNumber any
---@param enabled any
function VoiceChat.setEncryptionEnabled(radioNumber, enabled) end

---@param enabled any
function VoiceChat.setIntercomMicMode(enabled) end

function VoiceChat.setIsExternallyControlled() end

---@param mode any
function VoiceChat.setMicMode(mode) end

---@param options any
function VoiceChat.setOptions(options) end

function VoiceChat.setRadioChannel() end

---@param radioNumber any
---@param key any
function VoiceChat.setRadioEncryptionKey(radioNumber, key) end

---@param radioNumber any
---@param mode any
---@param frequency any
function VoiceChat.setRadioFrequency(radioNumber, mode, frequency) end

---@param radioNumber any
---@param frequency any
function VoiceChat.setRadioGuardReceiverFrequency(radioNumber, frequency) end

---@param radioNumber any
---@param modulation any
function VoiceChat.setRadioGuardReceiverModulation(radioNumber, modulation) end

---@param radioNumber any
---@param enabled any
function VoiceChat.setRadioGuardReceiverOnOff(radioNumber, enabled) end

---@param requested any
function VoiceChat.setRadioListRequest(requested) end

---@param radioNumber any
---@param modulation any
function VoiceChat.setRadioModulation(radioNumber, modulation) end

function VoiceChat.setRadioOnOff() end

---@param radioNumber any
---@param power any
function VoiceChat.setRadioPower(radioNumber, power) end

---@param radioNumber any
---@param enabled any
function VoiceChat.setRadioSquelchOnOff(radioNumber, enabled) end

---@param radioNumber any
---@param volume any
function VoiceChat.setRadioVolume(radioNumber, volume) end

---@param peerId any
---@param volume any
function VoiceChat.setTrackAudioVolume(peerId, volume) end

---@param mode any
function VoiceChat.setVoiceChatMode(mode) end

---@param start any
function VoiceChat.startStopTestSoundFilterOptions(start) end

function VoiceChat.startStream() end

function VoiceChat.startTestPeekMeter() end

---@param exit any
function VoiceChat.stopStream(exit) end

function VoiceChat.stopTestPeekMeter() end

function VoiceChat.testCallPeekMeterFunc() end

---@param volume any
function VoiceChat.updateCrewVolume(volume) end

---@param parameters any
function VoiceChat.updateSoundFilterParameters(parameters) end

---Enumerator for VoiceChat sides.
---@class VoiceChat.Side
---@field NEUTRAL number Neutral (0)
---@field RED number Red (1)
---@field BLUE number Blue (2)
---@field ALL number All (3)
VoiceChat.Side = {}

---Enumerator for VoiceChat room types.
---@class VoiceChat.RoomType
---@field PERSISTENT number Persistent (0)
---@field MULTICREW number Multicrew (1)
---@field MANAGEABLE number Manageable (2)
VoiceChat.RoomType = {}
