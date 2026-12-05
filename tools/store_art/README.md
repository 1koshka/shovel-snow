# Иконка и обложка

`scene.html` — 3D-сцена на three.js (персонаж с лопатой и питомцы из
Config.PetModels), `shot.js` снимает её Playwright'ом.

- `pets.js` — модели питомцев (`window.PETS = {...}`), выгружаются из игры
  облачным скриптом (одна деталь на строку `PET <Id> <json>`).
- three@0.160.0 лежит в `../node_modules` относительно страницы.
- Иконка: `scene.html?mode=icon&w=512&h=512`
- Обложка: `scene.html?mode=thumb&w=1920&h=1080&sub=...`

Готовые картинки — `docs/store/`.
