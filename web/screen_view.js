// The window over the game that shows a shared screen. It can be dragged by its title and made full screen.
// The wheel or two fingers zoom in, and then the picture can be dragged.
// The style is in shell.html. voice.js decides what it shows.
window.offichatScreenView = (function () {
	'use strict';

	const ENLARGE = 'M2 6V2h4M10 2h4v4M14 10v4h-4M6 14H2v-4';
	const CLOSE = 'M3 3l10 10M13 3L3 13';

	let view = null;
	// The part that zooms. It holds the picture, or a text while there is none.
	let stage = null;

	function button(label, shape, onClick) {
		const made = document.createElement('button');
		made.type = 'button';
		made.title = label;
		made.setAttribute('aria-label', label);
		made.innerHTML = `<svg viewBox="0 0 16 16"><path d="${shape}"/></svg>`;
		made.addEventListener('click', onClick);
		return made;
	}

	function toggleFullscreen() {
		if (document.fullscreenElement) {
			document.exitFullscreen();
		} else if (view.requestFullscreen) {
			view.requestFullscreen().catch(() => {});
		} else {
			// iPhones only enlarge videos.
			stage.querySelector('video')?.webkitEnterFullscreen?.();
		}
	}

	function makeDraggable(bar) {
		let grip = null;
		bar.addEventListener('pointerdown', (event) => {
			if (event.target.closest('button') || document.fullscreenElement) {
				return;
			}
			const place = view.getBoundingClientRect();
			grip = { x: event.clientX - place.left, y: event.clientY - place.top };
			bar.setPointerCapture(event.pointerId);
		});
		bar.addEventListener('pointermove', (event) => {
			if (!grip) {
				return;
			}
			// The title stays on the page, so that the window can always be fetched back.
			const left = Math.min(Math.max(event.clientX - grip.x, 60 - view.offsetWidth), window.innerWidth - 60);
			const top = Math.min(Math.max(event.clientY - grip.y, 0), window.innerHeight - bar.offsetHeight);
			view.style.left = `${left}px`;
			view.style.top = `${top}px`;
			view.style.transform = 'none';
		});
		for (const end of ['pointerup', 'pointercancel']) {
			bar.addEventListener(end, () => { grip = null; });
		}
	}

	function makeZoomable(frame) {
		const zoomed = stage;
		let zoom = 1;
		// How far the picture is moved, in pixels.
		let x = 0;
		let y = 0;
		const fingers = new Map();

		function move(newX, newY) {
			// The edges of the picture never come inside the frame.
			const mostX = (frame.clientWidth * (zoom - 1)) / 2;
			const mostY = (frame.clientHeight * (zoom - 1)) / 2;
			x = Math.min(Math.max(newX, -mostX), mostX);
			y = Math.min(Math.max(newY, -mostY), mostY);
			zoomed.style.transform = `translate(${x}px, ${y}px) scale(${zoom})`;
			frame.style.cursor = zoom > 1 ? 'grab' : '';
		}

		/** What is under the given point stays there. */
		function zoomTo(newZoom, clientX, clientY) {
			const place = frame.getBoundingClientRect();
			const fromMiddleX = clientX - place.left - place.width / 2;
			const fromMiddleY = clientY - place.top - place.height / 2;
			const limited = Math.min(Math.max(newZoom, 1), 8);
			const factor = limited / zoom;
			zoom = limited;
			move(fromMiddleX - (fromMiddleX - x) * factor, fromMiddleY - (fromMiddleY - y) * factor);
		}

		function spread() {
			const [one, other] = [...fingers.values()];
			return Math.hypot(one.clientX - other.clientX, one.clientY - other.clientY);
		}

		frame.addEventListener('wheel', (event) => {
			event.preventDefault();
			zoomTo(zoom * Math.exp(-event.deltaY / 400), event.clientX, event.clientY);
		}, { passive: false });
		frame.addEventListener('pointerdown', (event) => {
			fingers.set(event.pointerId, event);
			frame.setPointerCapture(event.pointerId);
		});
		frame.addEventListener('pointermove', (event) => {
			const before = fingers.get(event.pointerId);
			if (!before) {
				return;
			}
			if (fingers.size === 2) {
				const oldSpread = spread();
				fingers.set(event.pointerId, event);
				const [one, other] = [...fingers.values()];
				zoomTo(
					(zoom * spread()) / Math.max(oldSpread, 1),
					(one.clientX + other.clientX) / 2, (one.clientY + other.clientY) / 2);
				return;
			}
			fingers.set(event.pointerId, event);
			move(x + event.clientX - before.clientX, y + event.clientY - before.clientY);
		});
		for (const end of ['pointerup', 'pointercancel']) {
			frame.addEventListener(end, (event) => fingers.delete(event.pointerId));
		}
	}

	function hide() {
		if (!view) {
			return;
		}
		if (document.fullscreenElement === view) {
			document.exitFullscreen();
		}
		view.remove();
		view = null;
		stage = null;
	}

	// The full screen takes the keyboard away from the game, so give it back.
	document.addEventListener('fullscreenchange', () => {
		if (!document.fullscreenElement) {
			document.getElementById('canvas').focus();
		}
	});

	return {
		/** Opens the window, still empty. */
		show(texts, onClose) {
			hide();
			view = document.createElement('div');
			view.id = 'screen-view';
			// Clicks here must not take the keyboard away from the game.
			view.addEventListener('mousedown', (event) => event.preventDefault());
			const title = document.createElement('span');
			title.textContent = texts.title;
			const bar = document.createElement('div');
			bar.append(
				title,
				button(texts.enlarge, ENLARGE, toggleFullscreen),
				button(texts.close, CLOSE, onClose));
			makeDraggable(bar);
			const frame = document.createElement('div');
			frame.className = 'frame';
			stage = document.createElement('div');
			stage.className = 'stage';
			frame.append(stage);
			frame.addEventListener('dblclick', toggleFullscreen);
			makeZoomable(frame);
			view.append(bar, frame);
			document.body.append(view);
		},
		cover(on) {
			if (view) {
				view.style.visibility = on ? 'hidden' : '';
			}
		},
		/** Where the window is and how far it is zoomed stays. Without a video it shows the text. */
		setPicture(video, text = '') {
			if (!stage) {
				return;
			}
			const note = document.createElement('p');
			note.textContent = text;
			stage.replaceChildren(video ?? note);
		},
		hide,
	};
}());
