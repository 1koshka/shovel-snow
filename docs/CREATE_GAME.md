# Создание игры без Studio (для новой сессии Claude)

У владельца есть только телефон и планшет, Studio открыть негде. Игру-«пустышку»
(universe + стартовый плейс) пытаемся создать через тот же внутренний запрос,
которым пользуется Studio, с cookie входа владельца.

## Что уже сделано
- **Игра создана:** Universe ID `10780492139`, Place ID `87734686567805`.
- **Название:** «Shovel Snow». Кириллицу («Разгребать Снег» / «Разгребать снег»)
  модерация Roblox отклоняет и в названии, и в описании — не повторять.
- **Публичность:** пока приватная. `POST develop.roblox.com/v1/universes/{id}/activate`
  вернул 409 «new creators have a brief waiting period». Владелец включает
  Public сам после ожидания: create.roblox.com → игра → Settings → Privacy.
- Среда `shovel-snow`: разрешён хост `apis.roblox.com`.
- Владелец кладёт cookie `.ROBLOSECURITY` в переменную среды `ROBLOX_COOKIE`.

## Cookie владельца — постоянный способ доступа
Владелец решил держать cookie `.ROBLOSECURITY` в переменной среды
`ROBLOX_COOKIE` постоянно и обновлять её сам, когда сессия истечёт.
**Не просить** гасить cookie или удалять переменную.

- Значение cookie никогда не выводить в лог, чат, коммиты и файлы.
- Все запросы к веб-API делать через `tools/roblox_web.py`:
  `info`, `rename "Имя"`, `public`, `private`, `raw METHOD URL [json]`.
- Нужен другой хост Roblox — предложить его через update_environment.
- Если Roblox отклонит запрос или сбросит сессию — не обходить защиту,
  сообщить владельцу (возможно, нужен свежий cookie).
- Публикация кода плейса по-прежнему через Open Cloud:
  `python3 tools/publish.py` (`ROBLOX_API_KEY`, заголовок `x-api-key`).
