// Shows a shared screen. The game says where the picture goes, and draws the buttons itself. Our own screen can be
// seen as well. Until the game says so, it is a window that can be dragged by its title.
// The wheel or two fingers zoom in, and then the picture can be dragged.
// The style is in shell.html. voice.js decides what it shows.
window.offichatScreenView = (function () {
	'use strict';

	const ENLARGE = 'M2 6V2h4M10 2h4v4M14 10v4h-4M6 14H2v-4';
	const CLOSE = 'M3 3l10 10M13 3L3 13';

	let view = null;
	// The part that zooms. It holds the picture, or a text while there is none.
	let stage = null;
	// The preview of our own screen.
	let own = null;
	// Where the pictures go, {watched, own, holes, passive}, each [x, y, width, height] in parts of the page. The holes
	// are what the game shows in front of them. Clicks go through passive ones. Null for the window.
	let places = null;


	/**
	 * The page is always above the game, so what the game shows in front of a picture needs openings. They may lie over
	 * each other, so the edges of all of them make a grid, and only the cells outside of them stay.
	 */
	function cut([left, top, width, height], holes) {
		const wide = Math.ceil(width * window.innerWidth);
		const high = Math.ceil(height * window.innerHeight);
		const inside = (value, most) => Math.min(Math.max(Math.round(value), 0), most);
		const open = holes.map((hole) => ({
			from: inside((hole[0] - left) * window.innerWidth, wide),
			to: inside((hole[0] + hole[2] - left) * window.innerWidth, wide),
			down: inside((hole[1] - top) * window.innerHeight, high),
			end: inside((hole[1] + hole[3] - top) * window.innerHeight, high),
		})).filter((hole) => hole.to > hole.from && hole.end > hole.down);
		if (open.length === 0) {
			return '';
		}
		const edges = (most, ...keys) =>
			[...new Set([0, most, ...open.flatMap((hole) => keys.map((key) => hole[key]))])].sort((a, b) => a - b);
		const columns = edges(wide, 'from', 'to');
		const rows = edges(high, 'down', 'end');
		let path = '';
		for (let y = 0; y + 1 < rows.length; y++) {
			for (let x = 0; x + 1 < columns.length; x++) {
				if (!open.some((hole) =>
					hole.from <= columns[x] && hole.to > columns[x] && hole.down <= rows[y] && hole.end > rows[y])) {
					path += `M${columns[x]} ${rows[y]}H${columns[x + 1]}V${rows[y + 1]}H${columns[x]}z`;
				}
			}
		}
		return `path("${path || 'M0 0z'}")`;
	}

	/** Hidden pictures keep their size, because LiveKit stops fetching those without any. */
	function arrange(element, place) {
		if (!element) {
			return;
		}
		if (element.classList.contains('placed') !== Boolean(places)) {
			element.classList.toggle('placed', Boolean(places));
			element.removeAttribute('style');
		}
		element.style.visibility = places && !place ? 'hidden' : '';
		element.style.pointerEvents = places?.passive ? 'none' : '';
		element.style.clipPath = place ? cut(place, places.holes ?? []) : '';
		if (place) {
			[element.style.left, element.style.top, element.style.width, element.style.height] =
				place.map((part) => `${part * 100}%`);
		}
	}

	function arrangeAll() {
		arrange(view, places?.watched);
		arrange(own, places?.own);
	}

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
		} else if (!view) {
			return;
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
			if (event.target.closest('button') || document.fullscreenElement || places) {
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

	window.addEventListener('resize', arrangeAll);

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
			arrangeAll();
		},
		place(newPlaces) {
			places = newPlaces;
			arrangeAll();
		},
		/** The preview of our own screen, or null. Only seen where place() puts it. */
		setOwn(video) {
			own?.remove();
			own = null;
			if (video) {
				own = document.createElement('div');
				own.id = 'own-screen';
				own.style.visibility = 'hidden';
				own.append(video);
				document.body.append(own);
				arrangeAll();
			}
		},
		toggleFullscreen,
		/** Moves the picture to a small window above all others, or back. */
		async togglePopOut() {
			if (document.pictureInPictureElement) {
				await document.exitPictureInPicture();
			} else {
				await stage?.querySelector('video')?.requestPictureInPicture();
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
