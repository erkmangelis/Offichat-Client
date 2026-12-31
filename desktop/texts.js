'use strict';

const TEXTS = {
	tr: {
		settings: 'Ayarlar…', reload: 'Yenile', edit: 'Düzen', view: 'Görünüm',
		address: 'Ofisin adresi', badAddress: 'Bu adres açılamaz. https ile başlayan bir adres yaz.',
		key: 'Bas-konuş tuşu', noKey: 'Tuş seç', pressKey: 'Bir tuşa bas…', clear: 'Kaldır',
		keyHelp: 'Başka bir pencere öndeyken de çalışır. Bas-konuş ses ayarlarında kapalıysa mikrofonu açıp kapatır. '
			+ 'Yalnızca bu tuşa bakılır; bastığın diğer tuşlar kaydedilmez.',
		save: 'Kaydet', cancel: 'Vazgeç', retry: 'Yeniden dene', failed: 'Ofise ulaşılamadı.',
		share: 'Ne paylaşmak istiyorsun?',
	},
	en: {
		settings: 'Settings…', reload: 'Reload', edit: 'Edit', view: 'View',
		address: 'Address of the office', badAddress: 'This address can\'t be opened. Use one that starts with https.',
		key: 'Push-to-talk key', noKey: 'Choose a key', pressKey: 'Press a key…', clear: 'Remove',
		keyHelp: 'Also works while another window is in front. With push to talk off in the voice settings, it opens '
			+ 'and closes the microphone. Only this key is looked at; nothing else you press is kept.',
		save: 'Save', cancel: 'Cancel', retry: 'Try again', failed: 'The office could not be reached.',
		share: 'What do you want to share?',
	},
};

module.exports = (locale) => (locale.startsWith('tr') ? TEXTS.tr : TEXTS.en);
