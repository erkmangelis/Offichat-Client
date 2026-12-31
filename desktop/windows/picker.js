'use strict';

async function open() {
	const { sources, cancel } = await window.app.getSources();
	for (const { id, name, picture } of sources) {
		const image = document.createElement('img');
		image.src = picture;
		const button = document.createElement('button');
		button.title = name;
		button.append(image, name);
		button.addEventListener('click', () => window.app.pick(id));
		document.getElementById('sources').append(button);
	}
	const button = document.getElementById('cancel');
	button.textContent = cancel;
	button.addEventListener('click', () => window.app.pick(null));
}

open();
