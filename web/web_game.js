// The window over the game that shows a ready-made web game from the games folder. The style is in shell.html.
window.offichatWebGame = (function () {
	'use strict';

	let view = null;

	function close() {
		view?.remove();
		view = null;
		document.getElementById('canvas').focus();
	}

	return {
		open(path, title, closeText) {
			close();
			view = document.createElement('div');
			view.id = 'web-game';
			const name = document.createElement('span');
			name.textContent = title;
			const button = document.createElement('button');
			button.type = 'button';
			button.textContent = closeText;
			button.addEventListener('click', close);
			const bar = document.createElement('div');
			bar.append(name, button);
			const frame = document.createElement('iframe');
			frame.title = title;
			frame.src = path;
			// The arrow keys are for that game now.
			frame.addEventListener('load', () => frame.contentWindow.focus());
			view.append(bar, frame);
			document.body.append(view);
		},
	};
}());
