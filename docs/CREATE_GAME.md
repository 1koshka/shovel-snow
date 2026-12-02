# Создание игры без Studio (для новой сессии Claude)

У владельца есть только телефон и планшет, Studio открыть негде. Игру-«пустышку»
(universe + стартовый плейс) пытаемся создать через тот же внутренний запрос,
которым пользуется Studio, с cookie входа владельца.

## Что уже сделано
- Игра создана 2026-12-02 запросом `POST apis.roblox.com/universes/v1/universes/create`
  (`{"templatePlaceId": 95206881}`, шаблон Baseplate):
  **Universe ID `10780492139`, Place ID `87734686567805`**.
  Название «Разгребать Снег» задаётся в Creator Hub (хост develop.roblox.com среде не разрешён).
- Среда `shovel-snow`: разрешён хост `apis.roblox.com`.
- Владелец кладёт cookie `.ROBLOSECURITY` в переменную среды `ROBLOX_COOKIE`.

## Порядок действий
1. Проверить, что `ROBLOX_COOKIE` задана. Значение не выводить в лог и чат.
2. Найти актуальный способ, которым Studio создаёт новую игру (эндпоинт
   `apis.roblox.com/universes/v1/...` или аналог; CSRF-токен берётся из
   заголовка `x-csrf-token` ответа 403). Если нужен другой хост Roblox,
   предложить его через update_environment.
3. Создать игру «Разгребать Снег», сообщить владельцу Universe ID и Place ID.
4. Сразу попросить владельца завершить все сеансы Roblox (см. ниже) и удалить
   переменную `ROBLOX_COOKIE`.
5. Дальше публиковать только по Open Cloud API-ключу:
   `ROBLOX_UNIVERSE_ID=... ROBLOX_PLACE_ID=... ROBLOX_API_KEY=... python3 tools/publish.py`
   (ключ с правом universe-places → Write, IP `0.0.0.0/0`; через
   request_credential для `apis.roblox.com`, заголовок `x-api-key`).

Если Roblox отклонит запрос или сбросит сессию — не пытаться обойти защиту,
сообщить владельцу и предложить облачный Windows-компьютер со Studio.

## Как владелец гасит cookie
В другом браузере или в приложении Roblox (не в том Firefox, откуда брали
cookie): Настройки → Безопасность → «Выйти из всех остальных сеансов».
Затем выйти из аккаунта в Firefox.
