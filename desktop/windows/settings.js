'use strict';

const field = document.getElementById('address');
const keyButton = document.getElementById('key');
let texts = {};
let talkKey = null;

function showKey() {
	keyButton.textContent = talkKey?.name ?? texts.noKey;
}

async function open() {
	const settings = await window.app.getSettings();
	({ texts, talkKey } = settings);
	for (const element of document.querySelectorAll('[data-text]')) {
		element.textContent = texts[element.dataset.text];
	}
	field.value = settings.address;
	showKey();
}

keyButton.addEventListener('click', async () => {
	keyButton.textContent = texts.pressKey;
	// Or the space bar would press this button again.
	keyButton.blur();
	const pressed = await window.app.readKey();
	talkKey = pressed ?? talkKey;
	showKey();
});

document.getElementById('clear').addEventListener('click', () => {
	talkKey = null;
	showKey();
});

document.getElementById('form').addEventListener('submit', async (event) => {
	event.preventDefault();
	const isFine = await window.app.saveSettings({ address: field.value, talkKey });
	document.getElementById('error').textContent = isFine ? '' : texts.badAddress;
});

open();
