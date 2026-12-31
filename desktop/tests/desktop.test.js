'use strict';
const assert = require('node:assert');
const { EventEmitter } = require('node:events');
const test = require('node:test');
const { isOurs, readAddress } = require('../address');
const { TalkKey } = require('../talk_key');

const F8 = { kind: 'key', code: 66, name: 'F8' };

function create() {
	const hook = new EventEmitter();
	hook.isOn = false;
	hook.start = () => { hook.isOn = true; };
	hook.stop = () => { hook.isOn = false; };
	const changes = [];
	return { hook, changes, key: new TalkKey(hook, { 66: 'F8' }, (isDown) => changes.push(isDown)) };
}

test('only safe addresses are opened', () => {
	assert.equal(readAddress(' office.example.com '), 'https://office.example.com');
	assert.equal(readAddress('https://office.example.com/page?x=1'), 'https://office.example.com');
	assert.equal(readAddress('localhost:9000'), 'http://localhost:9000');
	assert.equal(readAddress('http://127.0.0.1:9000'), 'http://127.0.0.1:9000');
	for (const bad of ['', 'http://office.example.com', 'file:///etc/passwd', 'javascript:alert(1)', 'a b']) {
		assert.equal(readAddress(bad), null, bad);
	}
	assert.ok(isOurs('https://a.example/x', 'https://a.example'));
	assert.ok(!isOurs('https://a.example.evil.example', 'https://a.example'));
	assert.ok(!isOurs('', ''));
});

test('the chosen key opens and closes once, and other keys do nothing', () => {
	const { hook, changes, key } = create();
	key.use(F8);
	hook.emit('keydown', { keycode: 30 });
	hook.emit('keydown', { keycode: 66 });
	hook.emit('keydown', { keycode: 66 });
	hook.emit('keyup', { keycode: 66 });
	assert.deepEqual(changes, [true, false]);
});

test('without a key it does not listen at all', () => {
	const { hook, key } = create();
	assert.ok(!hook.isOn);
	key.use(F8);
	assert.ok(hook.isOn);
	key.use(null);
	assert.ok(!hook.isOn);
});

test('changing the key while it is held lets it go', () => {
	const { hook, changes, key } = create();
	key.use(F8);
	hook.emit('keydown', { keycode: 66 });
	key.use(null);
	assert.deepEqual(changes, [true, false]);
});

test('a key can be chosen by pressing it, but not with an ordinary click', async () => {
	const { hook, changes, key } = create();
	const pressed = key.read();
	hook.emit('mousedown', { button: 1 });
	hook.emit('mousedown', { button: 4 });
	assert.deepEqual(await pressed, { kind: 'button', code: 4, name: 'Mouse 4' });
	const calledOff = key.read();
	key.stopReading();
	assert.equal(await calledOff, null);
	assert.ok(!hook.isOn);
	assert.deepEqual(changes, []);
});
