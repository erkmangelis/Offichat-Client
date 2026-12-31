// The window over the game that shows a shared screen. It can be dragged by its title and made full screen.
// The style is in shell.html. voice.js decides what it shows.
window.offichatScreenView = (function () {
	'use strict';

	const ENLARGE = 'M2 6V2h4M10 2h4v4M14 10v4h-4M6 14H2v-4';
	const CLOSE = 'M3 3l10 10M13 3L3 13';

	let view = null;

	function button(label, shape, onClick) {
		const made = document.createElement('button');
		made.type = 'button';
		made.title = label;
		made.setAttribute('aria-label', label);
		made.innerHTML = `<svg viewBox="0 0 16 16"><path d="${shape}"/></svg>`;
		made.addEventListener('click', onClick);
		return made;
	}

	function toggleFullscreen(video) {
		if (document.fullscreenElement) {
			document.exitFullscreen();
		} else if (view.requestFullscreen) {
			view.requestFullscreen().catch(() => {});
		} else {
			// iPhones only enlarge videos.
			video.webkitEnterFullscreen?.();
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

	function hide() {
		if (!view) {
			return;
		}
		if (document.fullscreenElement === view) {
			document.exitFullscreen();
		}
		view.remove();
		view = null;
	}

	// The full screen takes the keyboard away from the game, so give it back.
	document.addEventListener('fullscreenchange', () => {
		if (!document.fullscreenElement) {
			document.getElementById('canvas').focus();
		}
	});

	return {
		show(video, texts, onClose) {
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
				button(texts.enlarge, ENLARGE, () => toggleFullscreen(video)),
				button(texts.close, CLOSE, onClose));
			makeDraggable(bar);
			video.addEventListener('dblclick', () => toggleFullscreen(video));
			view.append(bar, video);
			document.body.append(view);
		},
		hide,
	};
}());
