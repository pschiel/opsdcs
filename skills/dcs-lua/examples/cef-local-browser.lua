-- Run in the GUI environment to open a window with a WebViewWidget (CEF) showing a local URL (here the opsdcs-api health JSON); re-running closes the previous window.
local Window = require('Window')
local WebViewWidget = require('WebViewWidget')
local url = 'http://127.0.0.1:31491/health'
local width = 600

if _G.cefExampleWindow then
    _G.cefExampleWindow:close()
end

local window = Window.new(100, 100, width, 700, 'Local CEF Browser')
local browser = WebViewWidget.new()
_G.cefExampleWindow, _G.cefExampleBrowser = window, browser

browser:setBounds(0, 0, width, 700)
browser:browserCreated(function() browser:cefLoadUrl(url) end)
window:insertWidget(browser)
window:setVisible(true)
