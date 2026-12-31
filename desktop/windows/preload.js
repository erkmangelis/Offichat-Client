'use strict';
// For our own small windows only, and never for the page of the office.
const { contextBridge, ipcRenderer } = require('electron');

contextBridge.exposeInMainWorld('app', {
	getSettings: () => ipcRenderer.invoke('get-settings'),
	saveSettings: (settings) => ipcRenderer.invoke('save-settings', settings),
	readKey: () => ipcRenderer.invoke('read-key'),
	getSources: () => ipcRenderer.invoke('get-sources'),
	pick: (id) => ipcRenderer.send('pick', id),
});
