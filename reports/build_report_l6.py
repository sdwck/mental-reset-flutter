"""Builds the L6 (final project) report PDF from real sources, real test output and real screenshots."""
import html, subprocess
from pathlib import Path

import build_report as b

ROOT = b.ROOT
PAM = ROOT.parent
SH = ROOT / "l6_shots"
APK = PAM / "mental_reset" / "build" / "app" / "outputs" / "flutter-apk" / "app-release.apk"
WEB = PAM / "mental_reset" / "build" / "web"


def src(path, start=None, end=None):
    lines = (PAM / path).read_text(encoding="utf-8").splitlines()
    if start:
        i = next(n for n, l in enumerate(lines) if start in l)
        j = next((n for n, l in enumerate(lines[i + 1:], i + 1) if end and end in l), len(lines)) if end else len(lines)
        lines = lines[i:j]
        while lines and lines[-1].strip() in ("", "@override"):
            lines.pop()
    return f'<p class="cap">Файл <code>{path}</code></p><pre>{html.escape(chr(10).join(lines).rstrip())}</pre>'


def pre(text, cap):
    return f'<p class="cap">{cap}</p><pre>{html.escape(text.strip())}</pre>'


def img(name, n, cap):
    return f'<figure><img src="{(SH / name).as_uri()}"><figcaption>Рисунок {n} — {cap}</figcaption></figure>'


def row(*figs):
    return '<div class="row">' + "".join(figs) + "</div>"


TITLE = (b.TITLE.replace("по лабораторной работе № 4", "по лабораторной работе № 6")
         .replace("«State management и паттерн Repository с mock-данными»",
                  "«Локальная персистентность, offline-кэш, тесты, release-сборка. Защита проекта»"))


def build_info():
    rows = []
    if WEB.exists():
        size = sum(f.stat().st_size for f in WEB.rglob("*") if f.is_file())
        rows.append(["Web (release)", "<code>flutter build web --release</code>", f"build/web, {size / 1e6:.1f} МБ"])
    if APK.exists():
        rows.append(["Android APK (release)", "<code>flutter build apk --release --dart-define=API_URL=…</code>",
                     f"app-release.apk, {APK.stat().st_size / 1e6:.1f} МБ"])
    else:
        rows.append(["Android APK (release)", "<code>flutter build apk --release --dart-define=API_URL=…</code>",
                     "собирается при установленном Android SDK"])
    return b.table(["Платформа", "Команда", "Результат"], rows)


def body(test_out, diff_stat):
    n = iter(range(1, 100))
    p = [TITLE]
    p.append("<h2>Цель работы</h2><p>Завершить сквозной проект курса: добавить локальную персистентность и offline-режим, "
             "покрыть новую логику тестами, собрать release-версию приложения и подготовить его к защите. По каталогу тем "
             "этап L6 — «персистентность/offline-кэш, тесты, release-сборка + защита проекта». Для темы Mental Reset это "
             "означает: дневник сессий доступен без сети, а сессии, созданные или изменённые без сети, не теряются и "
             "отправляются на сервер при восстановлении связи.</p>")

    p.append("<h2>1. Итоговая функциональность проекта (L1–L6)</h2>")
    p.append(b.table(["Этап", "Что сделано в Mental Reset"], [
        ["L1–L2", "Тема и статический UI на Material 3: приветствие, практики (Breathe, Meditation, Focus Timer, Calm Canvas), звуки природы, дневник, профиль"],
        ["L3", "Навигация go_router с нижней панелью (StatefulShellRoute), форма сессии с валидацией"],
        ["L4", "Provider + ChangeNotifier, интерфейс <code>SessionRepository</code>, mock-реализация"],
        ["L5", "Собственный backend на ASP.NET Core (JWT, SQLite, CRUD, пагинация, файлы), <code>HttpSessionRepository</code>"],
        ["L6", "Offline-кэш и очередь синхронизации (<code>CachedSessionRepository</code>), 20 тестов, release-сборка, финальный интерфейс"],
    ]))

    p.append("<h2>2. Архитектура слоя данных после L6</h2><p>Offline-режим добавлен как <b>декоратор</b>: "
             "<code>CachedSessionRepository</code> реализует тот же интерфейс <code>SessionRepository</code> и оборачивает "
             "<code>HttpSessionRepository</code> из L5. Экраны и <code>SessionsModel</code> по-прежнему знают только интерфейс, "
             "а в корне композиции меняется одна строка.</p>")
    p.append(pre("""SessionsModel (Provider)
      │  SessionRepository (интерфейс L4)
      ▼
CachedSessionRepository  ── L6: кэш + очередь ──►  LocalSessionStore (shared_preferences)
      │  SessionRepository
      ▼
HttpSessionRepository ── ApiClient (JWT) ──► ASP.NET Core backend (SQLite)""", "Схема слоёв"))
    p.append(src("mental_reset/lib/main.dart", "final SessionRepository repository", "runApp("))

    p.append("<h2>3. Как отличить «нет сети» от ошибки сервера</h2><p>Кэш должен подменять данные только при обрыве "
             "связи. Если сервер ответил 404 или 400, показывать старые данные было бы неправильно. Поэтому <code>Err</code> "
             "получил флаг <code>offline</code>, который <code>ApiClient</code> выставляет только для ошибок транспорта "
             "(нет соединения, таймаут).</p>")
    p.append(src("mental_reset/lib/core/result.dart", "final class Err", None))
    p.append(src("mental_reset/lib/data/api_client.dart", "    } on TimeoutException", "    if (res.statusCode == 401)"))

    p.append("<h2>4. Локальное хранилище</h2><p>Данных темы немного (десятки сессий), поэтому выбран "
             "<code>shared_preferences</code> с JSON, а не SQLite: тот же пакет уже используется для JWT, на Android он "
             "хранит данные в SharedPreferences, в браузере — в localStorage. Хранятся три ключа: снимок списка, время снимка "
             "и очередь отложенных изменений (outbox). При выходе из аккаунта всё очищается, чтобы данные одного пользователя "
             "не достались другому.</p>")
    p.append(src("mental_reset/lib/data/local_session_store.dart", "class LocalSessionStore", None))

    p.append("<h2>5. CachedSessionRepository: чтение и запись без сети</h2>")
    p.append(b.table(["Операция", "Онлайн", "Без сети"], [
        ["getAll", "с сервера, первая страница сохраняется в кэш", "из кэша (поиск и пагинация локально); если кэша нет — ошибка"],
        ["getById", "с сервера, запись обновляется в кэше", "из кэша"],
        ["create", "на сервер, результат в кэш", "локальный id <code>local-…</code>, запись в кэш и в очередь"],
        ["update", "на сервер", "в кэш и в очередь; несколько правок схлопываются в одну"],
        ["delete", "на сервер", "из кэша, в очередь; если запись создана офлайн — просто удаляется из очереди"],
    ]))
    p.append(src("mental_reset/lib/data/cached_session_repository.dart",
                 "Future<Result<List<MindfulSession>>> getAll", "Future<Result<MindfulSession>> getById"))
    p.append(src("mental_reset/lib/data/cached_session_repository.dart",
                 "Future<Result<MindfulSession>> create", "Future<Result<MindfulSession>> update"))

    p.append("<h2>6. Синхронизация очереди</h2><p>Очередь отправляется по порядку при следующей загрузке списка или по "
             "кнопке синхронизации (Sync now). Если связь снова пропала, остаток очереди сохраняется. Если сервер отверг операцию "
             "(например, запись уже удалена на другом устройстве), операция снимается, чтобы очередь не застряла. После "
             "create локальный id в кэше заменяется серверным.</p>")
    p.append(src("mental_reset/lib/data/cached_session_repository.dart", "Future<SyncReport> sync() async", None))

    p.append("<h2>7. Интерфейс offline-режима</h2><p>Над дневником появляется плашка: нет связи, время снимка, число "
             "неотправленных изменений и кнопка синхронизации (Sync now). У неотправленной записи вместо стрелки — значок облака. "
             "В профиле есть переключатель Offline mode: <code>ApiClient</code> отвечает так же, как при реальном обрыве, "
             "что позволяет показать offline-режим на защите, не останавливая сервер.</p>")
    p.append(row(img("08_profile_offline.jpg", next(n), "профиль: включён режим без сети"),
                 img("09_new_session_form.jpg", next(n), "новая сессия создаётся без сети")))
    p.append(row(img("10_journal_offline.jpg", next(n), "сессия сохранена локально: плашка и значок «не отправлено» (облако со стрелкой)"),
                 img("11_journal_offline_restart.jpg", next(n), "backend остановлен, приложение перезапущено: данные и очередь из локального хранилища")))
    p.append(row(img("12_detail_offline.jpg", next(n), "детали сессии без сети — из кэша"),
                 img("13_journal_synced.jpg", next(n), "после синхронизации: сессия на сервере, плашки нет")))
    p.append("<p>Проверка на сервере после синхронизации: <code>GET /sessions</code> вернул total = 6, первая запись — "
             "«Breathing before the defense», созданная без сети, уже с серверным id.</p>")

    p.append("<h2>8. Финальный интерфейс</h2><p>К защите интерфейс переработан, логика слоёв не менялась. Общая тема "
             "собрана в <code>lib/ui/theme.dart</code>: ночная палитра, у каждой практики свой цвет и иконка, единые "
             "карточки, поля ввода, кнопки и нижняя навигация. Что изменилось:</p><ul>"
             "<li>своя иконка приложения (лотос) и сплэш-экран Android вместо стандартных Flutter;</li>"
             "<li>приветствие и вход с логотипом и градиентом, показ пароля, адрес сервера отдельной кнопкой;</li>"
             "<li>главный экран: приветствие по времени суток, сводка за неделю, плитки практик; нажатие открывает форму "
             "с уже выбранной практикой (<code>/home/new-session?type=…</code>);</li>"
             "<li>форма: выбор практики плитками вместо выпадающего списка, быстрые варианты длительности;</li>"
             "<li>дневник: карточки с иконкой практики и датой, общая статистика, пустое состояние с подсказкой;</li>"
             "<li>детали: цветная шапка по типу практики; профиль: статистика, любимая практика, статус синхронизации;</li>"
             "<li>весь интерфейс приведён к одному языку, английскому: раньше английские названия практик соседствовали с русскими экранами.</li></ul>"
             "<p>Попутно найден и исправлен баг из L5: сервер отдаёт время без пометки часового пояса "
             "(<code>2026-11-30T19:02:04</code>), и клиент показывал UTC вместо местного времени, на 2 часа раньше. "
             "Теперь такая строка читается как UTC (<code>MindfulSession.parseServerTime</code>), добавлены тесты.</p>")
    p.append(row(f'<figure><img src="{(SH / "00_app_icon.png").as_uri()}" style="max-height:5cm"><figcaption>Рисунок {next(n)} — иконка приложения</figcaption></figure>',
                 img("01_welcome.jpg", next(n), "приветствие"), img("02_login.jpg", next(n), "вход")))
    p.append(row(img("03_home.jpg", next(n), "главный экран"), img("04_journal.jpg", next(n), "дневник"),
                 img("05_detail.jpg", next(n), "детали сессии")))
    p.append(row(img("06_sounds.jpg", next(n), "звуки природы"), img("07_profile.jpg", next(n), "профиль")))

    p.append("<h2>9. Тестирование</h2><p>Добавлено 19 новых тестов. Unit-тесты используют поддельный сервер "
             "<code>FakeRemote</code> с флагом обрыва сети и не требуют backend-а. Widget-тест проверяет плашку и значок "
             "в дневнике. Интеграционный тест L5 работает с реальным backend-ом и пропускается, если сервер не запущен.</p>")
    p.append(b.table(["Файл", "Что проверяет"], [
        ["test/cached_repository_test.dart (14)", "кэширование, кэш после перезапуска, ошибка без кэша, 404 не маскируется, "
         "офлайн create/update/delete, схлопывание правок, синхронизация, обрыв посреди синхронизации, конфликт, очистка при выходе"],
        ["test/journal_offline_widget_test.dart (2)", "плашка не показывается онлайн; офлайн — плашка, значок, исчезновение после синхронизации"],
        ["test/session_time_test.dart (3)", "разбор времени сервера без часового пояса как UTC, сохранение времени через кэш"],
        ["test/http_repository_test.dart (1)", "L5: регистрация, JWT в prefs, CRUD, 404 и 401 на реальном backend-е"],
    ]))
    p.append(pre(test_out, "Вывод <code>flutter test</code> (backend запущен)"))

    p.append("<h2>10. Release-сборка</h2><p>Версия приложения поднята до <code>1.0.0+1</code>. Для Android в основной "
             "манифест добавлено разрешение <code>INTERNET</code>: в debug-сборке Flutter добавляет его сам, а без него "
             "release-APK не смог бы обратиться к серверу. Также задано имя приложения «Mental Reset» и разрешён HTTP к "
             "локальному лабораторному серверу (<code>usesCleartextTraffic</code>). Адрес сервера по умолчанию задаётся при "
             "сборке через <code>--dart-define=API_URL</code>, а на экране входа его можно поменять без пересборки "
             "(кнопка «Server: …»): IP ноутбука с backend-ом в другой сети будет другим. Адрес хранится в "
             "<code>shared_preferences</code>. Для доступа с телефона backend запускается командой "
             "<code>dotnet run --urls http://0.0.0.0:5080</code>.</p>")
    p.append(src("mental_reset/lib/data/api_client.dart", "class ServerConfig", "/// Общий HTTP-клиент"))
    p.append(build_info())
    p.append(src("mental_reset/android/app/src/main/AndroidManifest.xml", "<manifest", "<activity"))

    p.append("<h2>11. Изменения относительно L5</h2>")
    p.append(pre(diff_stat + "\nНовые файлы: lib/data/cached_session_repository.dart, lib/data/local_session_store.dart,\n"
                 "test/cached_repository_test.dart, test/fake_remote.dart, test/journal_offline_widget_test.dart",
                 "git diff --stat (L5 → L6)"))

    p.append("<h2>12. Ограничения</h2><p>Кэшируется первая страница списка (20 записей), чего достаточно для дневника. "
             "Конфликты решаются по правилу «последняя запись побеждает». Вход в аккаунт требует сети: без сервера нельзя "
             "проверить пароль. JWT и кэш хранятся без шифрования — это лабораторная конфигурация; в production следовало бы "
             "использовать flutter_secure_storage.</p>")

    p.append("<h2>Вывод</h2><ol>"
             "<li>Дневник работает без сети: данные берутся из локального кэша и переживают перезапуск приложения.</li>"
             "<li>Создание, правка и удаление без сети попадают в очередь и отправляются на сервер при восстановлении связи.</li>"
             "<li>Offline-слой добавлен декоратором поверх интерфейса из L4, экраны данных почти не менялись.</li>"
             "<li>Новая логика покрыта 19 unit- и widget-тестами, все 20 тестов проходят.</li>"
             "<li>Собрана release-версия; для Android исправлен манифест, без которого release-APK не имел бы доступа в сеть.</li>"
             "<li>Интерфейс переработан к защите: своя иконка и сплэш, единая тема, сводка и плитки практик; "
             "исправлен сдвиг времени на часовой пояс.</li></ol>")
    return "".join(p)


def main():
    test_out = (ROOT / "l6_flutter_test_output.txt").read_text(encoding="utf-8-sig")
    diff_stat = (ROOT / "l6_diff_stat.txt").read_text(encoding="utf-8-sig")
    out_html = ROOT / "L6_report.html"
    out_html.write_text(f"<!doctype html><html><head><meta charset='utf-8'><style>{b.CSS}</style></head><body>"
                        f"{body(test_out, diff_stat)}</body></html>", encoding="utf-8")
    out_pdf = ROOT / "PAM_L6_BobeicoVladislav.pdf"
    subprocess.run([b.EDGE, "--headless=new", "--disable-gpu", "--no-pdf-header-footer",
                    f"--print-to-pdf={out_pdf}", out_html.as_uri()], check=True, capture_output=True)
    print(out_pdf, out_pdf.stat().st_size)


if __name__ == "__main__":
    main()
