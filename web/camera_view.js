// Small pictures above the game: our own camera and those of the people around us. A click makes one bigger
// or smaller. The style is in shell.html. voice.js decides whom it shows.
window.offichatCameraView = (function () {
	'use strict';

	// Person id to {track, tile, video, label}.
	const shown = new Map();
	let names = {};
	let row = null;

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
		tile.addEventListener('click', () => tile.classList.toggle('big'));
		row.append(tile);
		shown.set(id, { track, tile, video, label });
	}

	function remove(id) {
		const { track, tile, video } = shown.get(id);
		track.detach(video);
		tile.remove();
		shown.delete(id);
	}

	return {
		/** Shows exactly these cameras: [{id, track, isOwn}]. The ones that stay are left alone. */
		show(cameras) {
			if (!row && cameras.length > 0) {
				row = document.createElement('div');
				row.id = 'camera-view';
				// Clicks here must not take the keyboard away from the game.
				row.addEventListener('mousedown', (event) => event.preventDefault());
				document.body.append(row);
			}
			for (const [id, { track }] of shown) {
				if (!cameras.some((camera) => camera.id === id && camera.track === track)) {
					remove(id);
				}
			}
			cameras.filter(({ id }) => !shown.has(id)).forEach(add);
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
