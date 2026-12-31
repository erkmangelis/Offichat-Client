'use strict';
// All that the page of the office gets from this program, see web/voice.js.
const { contextBridge, ipcRenderer } = require('electron');

contextBridge.exposeInMainWorld('offichatDesktop', {
	onTalkKey(callback) {
		ipcRenderer.on('talk-key', (_event, isDown) => callback(isDown));
	},
});
