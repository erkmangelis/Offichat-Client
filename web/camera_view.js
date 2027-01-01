// Small pictures above the game: our own camera and those of the people around us. A click makes one bigger
// or smaller. On the open floor they hang above the people, and in private rooms in a row on top. The style is in shell.html. voice.js decides whom it shows.
window.offichatCameraView = (function () {
	'use strict';

	// Person id to {track, tile, video, label}.
	const shown = new Map();
	let names = {};
	let row = null;
	let floor = null;
	let places = {};

	function add({ id, track, isOwn }) {
		const video = track.attach();
		// The sound comes separately, and iPhones only start videos by themselves when they are muted.
		video.muted = true;
		video.playsInline = true;
		const label = document.createElement('span');
		label.textContent = names[id] ?? '';
		const tile = document.createElement('div');
		tile.classList.toggle('own', isOwn);
		tile.append(video, label);
		tile.addEventListener('click', () => {
			tile.classList.toggle('big');
			arrange(id);
		});
		shown.set(id, { track, tile, video, label });
		arrange(id);
	}

	function remove(id) {
		const { track, tile, video } = shown.get(id);
		track.detach(video);
		tile.remove();
		shown.delete(id);
	}

	/** Big pictures are always in the row, where they don't cover the people. */
	function arrange(id) {
		const { tile } = shown.get(id);
		const place = tile.classList.contains('big') ? undefined : places[id];
		const parent = place ? floor : row;
		if (tile.parentElement !== parent) {
			parent.append(tile);
		}
		const [left, top, width, height] = (place ?? []).map((part) => `${part * 100}%`);
		tile.style.left = left ?? '';
		tile.style.top = top ?? '';
		// In the quick interface the picture fills a box. In the office it is a circle above the person.
		tile.classList.toggle('box', width !== undefined);
		tile.style.width = width ?? '';
		tile.style.height = height ?? '';
	}

	function createLayer(id) {
		const layer = document.createElement('div');
		layer.id = id;
		// Clicks here must not take the keyboard away from the game.
		layer.addEventListener('mousedown', (event) => event.preventDefault());
		document.body.append(layer);
		return layer;
	}

	return {
		/** Shows exactly these cameras: [{id, track, isOwn}]. The ones that stay are left alone. */
		show(cameras) {
			if (!row && cameras.length > 0) {
				floor = createLayer('camera-floor');
				row = createLayer('camera-view');
			}
			for (const [id, { track }] of shown) {
				if (!cameras.some((camera) => camera.id === id && camera.track === track)) {
					remove(id);
				}
			}
			cameras.filter(({ id }) => !shown.has(id)).forEach(add);
		},
		/** Person id to [x, y] or [x, y, width, height], in parts of the page. */
		place(newPlaces) {
			places = newPlaces;
			[...shown.keys()].forEach(arrange);
		},
		setNames(newNames) {
			names = newNames;
			shown.forEach(({ label }, id) => { label.textContent = names[id] ?? ''; });
		},
		setSpeaking(ids) {
			shown.forEach(({ tile }, id) => tile.classList.toggle('speaking', ids.includes(id)));
		},
	};
}());
