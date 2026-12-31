'use strict';
// Offichat in its own window. It shows the same page as the browser, and adds what a page can't do: a
// push-to-talk key that works while another program is in front.
const {
	app, BrowserWindow, desktopCapturer, dialog, ipcMain, Menu, session, shell, systemPreferences,
} = require('electron');
const fs = require('node:fs');
const path = require('node:path');
const { uIOhook, UiohookKey } = require('uiohook-napi');
const { isOurs, readAddress } = require('./address');
const { TalkKey } = require('./talk_key');
const getTexts = require('./texts');

/** What the page of the office may ask for. Everything else is refused. */
const PERMISSIONS = ['media', 'display-capture', 'fullscreen', 'speaker-selection', 'clipboard-sanitized-write'];
const COLOR = '#262b3d';

const keyNames = Object.fromEntries(Object.entries(UiohookKey).map(([name, code]) => [code, name]));
const talkKey = new TalkKey(uIOhook, keyNames, (isDown) => office?.webContents.send('talk-key', isDown));

let texts = null;
let settings = { address: '', talkKey: null };
let office = null;
let settingsWindow = null;
/** {window, sources, answer} while somebody chooses what to share. */
let picker = null;

const settingsFile = () => path.join(app.getPath('userData'), 'settings.json');

function loadSettings() {
	try {
		settings = { ...settings, ...JSON.parse(fs.readFileSync(settingsFile(), 'utf8')) };
	} catch {
		// The first start.
	}
	settings.address = readAddress(settings.address) ?? '';
}

function openOffice() {
	if (!office) {
		office = new BrowserWindow({
			width: 1280,
			height: 800,
			backgroundColor: COLOR,
			// Voice goes on behind other windows.
			webPreferences: { preload: path.join(__dirname, 'preload.js'), sandbox: true, backgroundThrottling: false },
		});
		office.on('closed', () => {
			office = null;
			app.quit();
		});
		const page = office.webContents;
		page.on('will-navigate', (event) => {
			if (!isOurs(event.url, settings.address)) {
				event.preventDefault();
			}
		});
		page.setWindowOpenHandler(({ url }) => {
			if (/^https?:/.test(url)) {
				shell.openExternal(url);
			}
			return { action: 'deny' };
		});
		page.on('did-fail-load', (_event, code, _text, _url, isMainFrame) => {
			// -3 is a page that was replaced by another before it was there.
			if (isMainFrame && code !== -3) {
				askAfterFailure();
			}
		});
	}
	office.loadURL(settings.address).catch(() => {});
}

async function askAfterFailure() {
	const { response } = await dialog.showMessageBox(office, {
		type: 'warning', message: texts.failed, detail: settings.address, buttons: [texts.retry, texts.settings],
	});
	if (response === 0) {
		openOffice();
	} else {
		openSettings();
	}
}

/** A small window with a page of our own. */
function openSmall(page, title, width, height) {
	const window = new BrowserWindow({
		width, height, title, parent: office ?? undefined, modal: Boolean(office), show: false, minimizable: false,
		backgroundColor: COLOR, useContentSize: true,
		webPreferences: { preload: path.join(__dirname, 'windows', 'preload.js'), sandbox: true },
	});
	window.removeMenu();
	window.on('page-title-updated', (event) => event.preventDefault());
	window.once('ready-to-show', () => window.show());
	window.loadFile(path.join(__dirname, 'windows', page));
	return window;
}

function openSettings() {
	if (settingsWindow) {
		settingsWindow.focus();
		return;
	}
	settingsWindow = openSmall('settings.html', 'Offichat', 460, 340);
	settingsWindow.on('closed', () => {
		settingsWindow = null;
		talkKey.stopReading();
	});
}

function setPermissions() {
	const mayUse = (permission, address) => PERMISSIONS.includes(permission) && isOurs(address, settings.address);
	session.defaultSession.setPermissionCheckHandler((_page, permission, origin) => mayUse(permission, origin));
	session.defaultSession.setPermissionRequestHandler(async (_page, permission, answer, details) => {
		if (!mayUse(permission, details.requestingUrl)) {
			answer(false);
			return;
		}
		if (permission === 'media' && process.platform === 'darwin') {
			for (const type of details.mediaTypes ?? []) {
				await systemPreferences.askForMediaAccess(type === 'video' ? 'camera' : 'microphone');
			}
		}
		answer(true);
	});
	session.defaultSession.setDisplayMediaRequestHandler(async (request, answer) => {
		const source = isOurs(request.securityOrigin, settings.address) ? await pickSource() : null;
		// Without the sound of the computer: that has the voices of the others in it, who would hear themselves.
		answer(source ? { video: source } : {});
	}, { useSystemPicker: true });
}

async function pickSource() {
	if (picker) {
		return null;
	}
	const isWayland = process.env.XDG_SESSION_TYPE === 'wayland';
	const sources = await desktopCapturer.getSources({
		types: ['screen', 'window'], thumbnailSize: { width: 400, height: 240 },
	});
	if (isWayland || !office) {
		// There the system asked already.
		return sources[0] ?? null;
	}
	return new Promise((resolve) => {
		const answer = (source) => {
			const { window } = picker ?? {};
			picker = null;
			resolve(source);
			window?.destroy();
		};
		picker = { sources, answer, window: openSmall('picker.html', texts.share, 720, 480) };
		picker.window.on('close', () => answer(null));
	});
}

/** Answers our own small windows only. */
function handle(name, getWindow, answer) {
	ipcMain.handle(name, (event, ...values) => {
		if (event.sender !== getWindow()?.webContents) {
			throw new Error('Not allowed');
		}
		return answer(...values);
	});
}

function answerWindows() {
	const ours = () => settingsWindow;
	handle('get-settings', ours, () => ({ ...settings, texts }));
	handle('read-key', ours, () => talkKey.read());
	handle('save-settings', ours, (changed) => {
		const address = readAddress(changed.address);
		if (!address) {
			return false;
		}
		const isElsewhere = address !== settings.address;
		settings = { address, talkKey: changed.talkKey };
		fs.writeFileSync(settingsFile(), JSON.stringify(settings, null, '\t'));
		talkKey.use(settings.talkKey);
		if (isElsewhere || !office) {
			openOffice();
		}
		settingsWindow.close();
		return true;
	});
	handle('get-sources', () => picker?.window, () => ({
		cancel: texts.cancel,
		sources: picker.sources.map(({ id, name, thumbnail }) => ({ id, name, picture: thumbnail.toDataURL() })),
	}));
	ipcMain.on('pick', (event, id) => {
		if (event.sender === picker?.window.webContents) {
			picker.answer(picker.sources.find((source) => source.id === id) ?? null);
		}
	});
}

function setMenu() {
	Menu.setApplicationMenu(Menu.buildFromTemplate([
		{
			label: 'Offichat',
			submenu: [
				{ label: texts.settings, click: openSettings },
				{ label: texts.reload, click: () => office?.reload() },
				{ type: 'separator' },
				{ role: 'quit' },
			],
		},
		{ label: texts.edit, submenu: [{ role: 'cut' }, { role: 'copy' }, { role: 'paste' }, { role: 'selectAll' }] },
		{ label: texts.view, submenu: [{ role: 'togglefullscreen' }, { role: 'toggleDevTools' }] },
	]));
}

if (app.requestSingleInstanceLock()) {
	app.on('second-instance', () => {
		if (office?.isMinimized()) {
			office.restore();
		}
		(office ?? settingsWindow)?.focus();
	});
	app.on('window-all-closed', () => app.quit());
	app.on('will-quit', () => talkKey.stop());
	app.whenReady().then(() => {
		texts = getTexts(app.getLocale());
		loadSettings();
		setMenu();
		setPermissions();
		answerWindows();
		talkKey.use(settings.talkKey);
		if (settings.address) {
			openOffice();
		} else {
			openSettings();
		}
	});
} else {
	app.quit();
}
