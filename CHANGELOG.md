# Changelog

All notable changes to this project will be documented in this file.

## 2026-12-24 — khabarestan.com at the left in the panel too

- User request: move the khabarestan.com in the middle of the story picture to the left as well.
- In the 3:4 panel the last line now has the publisher's name (the source) at the right and "khabarestan.com" at the left end, instead of "khabarestan.com · source" together. The fingerprint changed, so pictures are redrawn (Regenerate in the admin for existing zips).

## 2026-12-24 — Admin can regenerate story zips

- User request: admin should be able to regenerate zip stories.
- Admin > Story Zips: **Regenerate** on each zip and **Regenerate all** per day (admins only, with a confirmation). It deletes the zip, its poster and the drawn story pictures, then queues the zip again; the 5-minute `StoryAnimationScheduler` sweep draws the pictures with the current layout and text, builds the zip and sends it to the admin bot. The zip is off the front page until it is rebuilt.
- `StoryAnimation#regenerate!`, `StoryPicture#remove`, routes `regenerate` and `regenerate_run`. Tests added. No migrations.

## 2026-12-23 — Admin can trigger sending story zips

- User request: admin should be able to trigger sending story zips.
- Admin > Story Zips has three new buttons (admins only, editors don't see them): **Make and send zips now** (plans today's zips without waiting for the daily time; a day that already has zips is refused with a hint), **Send all again** per day, and **Send again / Send to bot** per zip.
- Resending clears `sent_at` and sets the zip to pending (`StoryAnimation#resend!`); the existing 5-minute `StoryAnimationScheduler` sweep builds a missing file and uploads it to the admin bot. Nothing runs inside the request, because a zip upload can take minutes.
- Routes: `resend` (member), `make_now` and `resend_run` (collection). Tests added. No migrations.

## 2026-12-23 — Strip below the story panel: source right, khabarestan.com left

- User request: khabarestan is the publisher, not the source; it belongs at the left end of the line.
- The strip under the panel shows "منبع: <feed's source>" at the right and "khabarestan.com" at the left end (`StoryPicture#place` got an `align:` option). The line inside the panel is unchanged.

## 2026-12-23 — Source line back inside the story panel

- User request: the 3:4 panel used to carry the source line too; restore it.
- `StoryPicture` panel again ends with "khabarestan.com · <publisher>" under the teaser, as before. The "منبع: …" line in the strip below the panel stays. Pictures are redrawn (the layout fingerprint changed).

## 2026-12-22 — Story picture is 9:16 with a 3:4 panel inside

- User request: the story picture should be 9×16, with the content 3×4, empty padding above and the source explained below.
- `StoryPicture` now draws 720×1280 (9:16): a 200 px empty dark band on top, the story panel 720×960 (3:4: photo, category, headline, teaser) and, in the strip below, the line "منبع: <publisher> · khabarestan.com". This replaces the 600×800 canvas from earlier today.
- The layout is part of the picture's file fingerprint, so old pictures are not reused. Zips already built keep the old look until rebuilt.
- Tests updated (size, empty band, photo sampled inside the panel). No migrations.

## 2026-12-22 — Stories showed `&quot;` instead of quotation marks

- User report: stories had HTML code instead of quotation marks.
- Cause: `story_page_text` used `strip_tags`, which returns HTML-escaped text. The story picture escaped it again, and the story viewer sets it as plain `textContent`, so `"` appeared as `&quot;` (and `&` as `&amp;`).
- Fix (second pass; the first attempt still showed `&quot;`): the text is unescaped right after `strip_tags`, and cut with `String#truncate` instead of the `truncate` view helper, which HTML-escapes its result again. New helper test covers it. Original note: the text is unescaped right after `strip_tags` (`app/helpers/news_helper.rb`). Fixes both the story viewer on the site and the story pictures in the zip. The picture's file name includes the teaser text, so affected pictures are redrawn automatically; zips already built keep the bug until rebuilt.
- No migrations.

## 2026-12-22 — Story pictures in the zip are 600×800

- User request: the zipped story images should be 600x800 (were 720×1280).
- `StoryPicture` now draws 600×800 (3:4). Margins, text sizes and text-box heights were scaled so the headline, teaser and badge still fit; the photo is cropped to the new ratio.
- The size is part of the picture's file fingerprint, so old 720×1280 files are not reused; zips built from now on get the new size (old ones are pruned after 3 days).
- Test updated. No migrations.

## 2026-12-22 — Bold in the admin Telegram notification

- User report: the admin bot's message showed literal `**…**` instead of bold in Telegram.
- Cause: `TelegramAdminNotifier#notification_text` escaped the LLM's Markdown for HTML mode but never converted it. Channel posts already did (`PostMarkup`).
- Fix: the body preview now goes through `PostMarkup.html` (after truncation, so a cut-off marker is dropped), and the title through `PostMarkup.plain` inside its `<b>`.

## 2026-12-19 — Junk request bodies get a 400, not a 500

- User report: `Rack::Multipart::BoundaryTooLongError` ("multipart boundary not found within limit") on `POST https://worker.khabarestan.com/`.
- Cause: a client (likely a scanner) sent a multipart POST whose boundary never appears. `Rack::MethodOverride` parses every POST body, before Rails' exception handling. It catches only some of Rack's parse errors, so this one reached Puma as a 500 and Sentry reported it. A PATCH or PUT got a 500 too: Rails 8.0 doesn't turn Rack's multipart errors into `ActionController::BadRequest`, and rendering the error page parses the body again and fails.
- New middleware `RejectUnparseableRequests` (`lib/reject_unparseable_requests.rb`), inserted just before `Rack::MethodOverride`. It parses every form body first and answers **400 Bad Request** to any `Rack::BadRequest` error: bad boundary, empty body, too many parts, query limits. The rejection is logged as a warning. Rack caches the parse, so nothing is parsed twice. JSON bodies (the llmondemand webhook) are not touched.
- Sentry now ignores `Rack::BadRequest` errors (`config/initializers/sentry.rb`).
- Tests: `test/integration/malformed_request_test.rb` (junk POST to the worker host root, junk PATCH to an admin form). No migrations. Full suite green (972 runs).

## 2026-12-18 — Web tools switch per prompt

- User prompt: "web_tools should be part of every prompt model and admin can turn it on and off".
- Each prompt has a new `web_tools` switch. It is on by default, so nothing changes until an admin turns it off.
  - Migration `20261218000001_add_web_tools_to_prompts` adds `prompts.web_tools` (boolean, default true, not null). **Not run**: run `bin/rails db:migrate` when deploying. `db/schema.rb` is updated by hand.
  - Admins turn it on or off on `/admin/prompts/:id/edit` ("Web tools" switch). Editors see it but can't change it. The prompt list and prompt page show an On/Off badge.
  - `LlmarktSubmitter` reads the switch from each request's prompt (`Prompt.web_tools_for_version`) every time it submits a job. A change therefore also applies to tasks that are already queued or are resubmitted. A request without a prompt uses `LlmarktClient::WEB_TOOLS` (true).
  - Each debug curl uses its prompt's switch (`Prompt.web_tools_for`).
- Tests added for the switch (admin can change it, editors can't) and for the submitted value. Full suite green (970 runs).

## 2026-12-18 — llmondemand web tools on every job

- User prompt: "web_tools is added to llmondemand.com check the documentation and make sure we set it to true in all our calls, also tell me if i need to update the prompts manually".
- Every llmondemand job (`POST /jobs`) now sends `web_tools: true`. The model can look things up on the web (Ollama web_search / web_fetch, at most 12 lookups per run). llmondemand's default is `false`.
  - `LlmarktClient::WEB_TOOLS` (true) is the default of the new `web_tools:` argument of `LlmarktClient.submit_job`. All stages use it: analyze, rewrite, translate, refine.
  - The admin "debug curl" command (`LlmJobCurl`) also includes `web_tools: true`, so it matches what is really sent.
- Prompts need no change for the flag to work. They live in the database, and any change is made by hand on `/admin/prompts`.
- No migrations. Test added to `llmarkt_client_test.rb`.

## 2026-12-16 — Timestamp fits on one line under the thumbnail

- User prompt: "make post-media a little wider so meta fits in one line".
- The image column is a little wider, so the timestamp under the thumbnail fits on one line. Widths were measured in the browser against the longest labels ("۲۳ ساعت پیش", "۵۹ دقیقه پیش", "۳۰ اردیبهشت", "59 min ago").
  - Sidebar: 88×50 (was 64×48). The 16:9 shape keeps each row at 85px (was 83px).
  - Mobile main column: 96×72 (was 90×66).
  - Desktop main column: unchanged at 110×80; the labels already fit.
- The timestamp under the thumbnail now never wraps. If it is ever too long, it is cut with "…".
- No migrations. CSS only; checked in the browser at 1366px and 390px wide.

## 2026-12-16 — Compact sidebar, 10 latest stories

- User prompt: "can we make the sidebar more compact so more news are seen in the window".
- Sidebar rows are smaller. Thumbnails are 64×48 (were 80×60). Rows have less padding. Titles are smaller, with tighter line spacing, and stop after 3 lines. The date is smaller. The category label and tag chips are hidden in the sidebar; the title still has the category colour. Block titles and category rows are tighter, and the sidebar has less space at the top on mobile.
- Each "Latest news" row is now 83px tall. The sidebar lists 10 stories instead of 6, set by the new `NewsController::SIDEBAR_STORY_COUNT`. All 10 take about 870px.
- The sidebar title rule now uses `.sidebar .post-item .post-title`. This selector is more specific than the mobile `.post-item` rules, so it no longer needs `!important`.
- No migrations. Full suite green (966 runs); rubocop clean. Checked in the browser on the local dev server.

## 2026-12-16 — News list rows: no year in the date

- User prompt: "can we remove year from meta_html?".
- The date in news list rows (`_post_item`) no longer shows the year: "۵ آذر" instead of "۵ آذر ۱۴۰۵" in Persian, and "26 Nov" instead of "26 Nov 2026" in English. It only shows for stories older than a week; newer ones say "x ago". The `datetime` attribute still has the full date.
- `story_timestamp` and `jalali_date_string` now take `include_year:` (default `true`). Story pages, lead modules and overlay cards still show the year.
- No migrations. Full suite green (966 runs).

## 2026-12-16 — News list rows: timestamp under the thumbnail

- User prompt: "improve my changes in @app/views/news/_post_item.html.erb".
- The timestamp now sits under the thumbnail in a `.post-media` column. Fixed the sizing: inside the column, `.thumb`'s `flex: 0 0 110px` set its height instead of its width. The column now has a fixed width set by `--thumb-w`/`--thumb-h` (110×80, 90×66 on mobile, 80×60 in the sidebar), so the sidebar no longer needs `!important`.
- If a story has no image, there is no media column and the timestamp stays under the title.
- Small fixes: the thumbnail link is hidden from screen readers and skipped by Tab, since the title link goes to the same page. The clock icon is marked decorative. The image uses `decoding="async"`. The text column has `min-width: 0` so long titles cannot push the layout wider.
- No migrations. Controller tests green (425 runs).

## 2026-12-10 — Articles page redesign for many feeds

- User prompt: "https://admin.khabarestan.com/articles is very messy when we have many feeds, redesign it".
- The row of one button per feed is replaced by a compact filter card. It has a search box, a new **Publisher** dropdown (with article counts), a **Feed** dropdown grouped by publisher (with counts; disabled feeds are marked), and **Hide posted** / **Archived** switches. It applies itself as soon as a choice changes (new `auto-submit` Stimulus controller). Picking another publisher clears the feed choice.
- Active filters show as removable chips with a **Reset all** link. The header shows how many articles match.
- "Analyze unanalyzed" and "Reanalyze all" moved into an **Analysis** dropdown next to **Fetch feeds now**.
- Table: the feed column is gone. Each title has a grey "publisher · feed" line under it, and each part is a link that filters to it. An empty result shows a message. The bulk-action bar is a single slim line.
- New `publisher_id` filter (`Admin::ArticlesController`). No migrations. 2 new tests; full suite green.

## 2026-12-10 — Task Queue search also looks in translations

- User prompt: "seach should also happen in translations".
- The Task Queue (`/admin/tasks`) search now also finds tasks whose article has a translation with matching title or description (body), Persian or English. Before, it only checked the article's own title and description. This also applies to Bulk change, which uses the same search. `%` and `_` are matched literally.
- The Articles and Translations pages already search translations (previous entry). The public Persian site's search already covers the translated title and body.
- No migrations. 1 new test; full suite green.

## 2026-12-09 — Admin search covers article and translation descriptions

- User prompt: "admin should be able to search for text in article description or in article's translation description".
- **Articles** (`/admin/articles`): the search box now matches the article's title and description and any of its translations' title and description (body), whether the text is English or Persian. Before, Persian text was only matched against translated titles and English text only against the article itself. Each article is listed once, however many translations match.
- **Translations** (`/admin/translations`): the search also matches the article's description and the translation's description (body), not only the two titles.
- `%` and `_` typed in the search box are matched literally.
- The old test "farsi search does not match english source fields" contradicted this and was replaced. No migrations. 4 new tests; full suite green.

## 2026-12-09 — Task Queue: bulk change model or status

- User prompt: "admin should be able to change the model or status for all tasks of certain status or kind or model".
- New admin-only **Bulk change** panel on `/admin/tasks`. It applies to every task matching the current status, kind and model filters and the search box (not only the visible page). It needs at least one filter or a search, shows how many tasks match, and asks for confirmation. Completed tasks are never changed.
  - **Model** (a text box that suggests the saved llmondemand models and the models already in the queue): every request of each task gets the new model, and so does the rewrite or translation it produces. Running tasks start over on the new model; failed ones get a new job on the new model when retried.
  - **Status → pending** puts failed and running tasks back in the queue. **Status → failed** cancels pending and running tasks with "Cancelled by admin (bulk change)". A cancelled running job's late webhook is ignored, and a retry starts a new job.
  - Pending tasks are submitted by the recovery poller within 5 minutes (or Housekeeping → Resubmit pending tasks now), so a large change doesn't wait on llmondemand.
- `Task.bulk_change_model!`, `Task.bulk_change_status!`, `Task#change_model!`, route `PATCH /admin/tasks/bulk_update`.
- No migrations. 8 new tests; full suite green.

## 2026-12-09 — Channel posts: the LLM's **bold** is shown as bold

- User prompt: "posts should be posted in channels as html when possible — **مالیات:** is not shown as bold right now".
- New `PostMarkup` turns the Markdown LLMs write into translations (`**bold**`, `__bold__`, `# heading` lines) into each channel's own markup instead of showing the asterisks:
  - Telegram and HTML-format custom channels: `<b>…</b>` (HTML parse mode, as before; the rest of the text is still escaped).
  - Bale, plain-format custom channels and WhatsApp: `*…*`, which they render as bold.
  - Instagram, TikTok and story-zip captions: the markers are removed.
- Unpaired markers (e.g. after a long body is cut to fit a photo caption) are dropped. Caption length is measured on the converted text.
- No migrations. 11 new tests; full suite green.

## 2026-12-09 — Settings page: refresh llmondemand models on demand

- User prompt: "admin should have a settings page where admin can refresh the models from llmondemand so we don't fetch regularly".
- New admin-only **Settings** page (`/admin/settings`, sidebar under Infrastructure). **Refresh models from llmondemand** calls `https://www.llmondemand.com/api/v1/models` once and saves the answer. The page lists the saved models (name, display name, family, workers, vision, offered or not, which prompts use each) and when they were last refreshed.
- The list is saved in a new `llm_models` table (migration `20261209000004_create_llm_models`, **not run** — needs `bin/rails db:migrate`). Models llmondemand stops listing are kept and marked "not offered", so an empty answer doesn't wipe the list.
- The prompt model picker and the article comparison panels read the saved list and no longer call llmondemand. The 10-minute cache (`LlmModels`) and the prompt page's "Refresh list" link are gone; the picker links to Settings. After migrating, press Refresh once to fill the list.
- 9 new tests; full suite green.

## 2026-12-09 — Model list: empty answers not cached, clearer message

- User prompt: "models are retrieved using https://www.llmondemand.com/api/v1/models".
- Checked: the app already calls that URL (`llmarkt_api_url` is `https://www.llmondemand.com/api/v1`) with the API key and gets `200`, but llmondemand currently answers `[]` — it lists only models a worker is serving.
- `LlmModels` no longer caches an empty list, so models appear as soon as workers come online instead of up to 10 minutes later.
- The prompt edit page's fallback text now says the grid offers no models right now (or the list failed), or that llmarkt isn't configured, with a **Try again** link — instead of always asking whether llmarkt is configured.
- 1 new test; no migration.

## 2026-12-09 — Task Queue: filter by model

- User prompt: "admin should be able to filter Task Queue with model".
- `/admin/tasks` has a **Model** filter row under Status and Kind: one toggle button per model used by any task, most used first, with counts. It filters on the task's model, which for a task with two prompts is the first request's model.
- All three filter rows combine, and each row's badges show "within the other filters / total" when another filter is active (status and kind now also count within the selected model).
- The stale "processed by an external worker client" note now says tasks run on llmondemand.
- 1 new test; no migration.

## 2026-12-09 — `tag` and `feature` prompts removed

- User prompt: "prompt analyze is doing the tagging, do we need tag prompt? also feature prompt is not used either".
- **Tags:** the `analyze` task already adds each new article's AI tags. Removed the separate `tag` prompt, the `tag` task kind and `bin/rails bbc:tag`, along with `TagGenerator.requests/process/store/tagged?/untagged_candidates`. `TagGenerator` now only stores and reads tags (`attach`, `tags_for`, …). The article page no longer says "AI topic tagging hasn't run yet".
- **Featured stories:** the AI pick (`bin/rails bbc:feature`) was never scheduled, so the homepage always used the category/recency ranking. Removed the `feature` prompt, the `feature` task kind, the rake task and the cache; `FeaturedSelector.select` is now just that ranking.
- Migration `20261209000003_remove_tag_and_feature_prompts` (**not run**, irreversible): deletes the two prompts with their version history, plus any `tag`/`feature` tasks and their usage rows. `articles.tags_generated_at` is kept but no longer written. Migration `…000002` no longer copies models for those two prompts.

## 2026-12-09 — llmondemand only: models per prompt, Ollama servers and worker removed

- User prompts: "we are using llmondemand, not local ollama server, do we still need OllamaServer?" / "yes, drop fallback / llmondemand advertises it's models, admin picks a model for each prompt".
- **Models per prompt.** The prompt edit page has an admin-only model list loaded from llmondemand's `GET /models` (display name and worker count, cached 10 minutes, **Refresh list** button). A model the grid stopped offering stays selectable; without a list the field is a text box. Lists show each prompt's model, "same as the rewrite task" for an empty half of a two-prompt stage, or a red "not set" badge.
- Every LLM action takes its model from the stage's prompts. With none set, admin actions show "No model is set for the … prompt", the Telegram admin bot answers the same, rake tasks abort, and feed ingestion stores articles without queueing a rewrite (or skips only the analysis).
- **Ollama fallback removed:** `OllamaServer` and its admin page, the `/api/tasks/next|complete|fail` worker API and its `worker_api_token` credential, `Task.claim_next!`, the `ollama_url` credential, and the `worker/` program. `worker/.env` and the untracked `worker-go/` folder were left alone — delete them yourself if no longer needed.
- **Recovery instead of fallback:** a new `LlmTaskRecovery` poller (worker role, every 5 minutes) resubmits tasks whose submission failed and claimed tasks whose job went silent past 30 minutes. Also `bin/rails bbc:resubmit_pending` and **Resubmit pending tasks now** on House Keeping. A failed task's **Retry** submits a new job when llmondemand can't retry the old one.
- Article page: **Run Rewrites/Translations on Models** list llmondemand's models; the per-rewrite Translate picker defaults to the translate prompt's model. Server badges removed from rewrites, translations and tasks.
- Debug curl panels now show the llmondemand `POST /jobs` request (`$LLMARKT_API_KEY` placeholder).
- Migration `20261209000002_move_models_to_prompts_and_drop_ollama_servers` (**not run** — needs `bin/rails db:migrate`, after `20261209000001`): copies today's server models onto prompts without one, then drops `ollama_servers` and `ollama_server_id` on rewrites, translations and tasks. Check `/admin/prompts` afterwards.
- Tests: prompt models assigned globally in `test_helper`; new tests for `LlmModels`, the picker, refresh, missing models, resubmission, housekeeping and comparison runs.

## 2026-12-09 — Prompt model: show the default, keep comparison picks

- User prompt: "should we not prefill the llm_model column based on current values?" — Not prefilled: a blank model keeps following the Ollama server settings (and the per-server translate chaining), and copying today's values would freeze them.
- The prompt list, prompt page and the model field's placeholder now show what a blank model currently means, e.g. "Default: qwen3:14b (Local)" (`Prompt#default_server_model`, `prompt_default_model_label`).
- Side-by-side comparison runs (**Run Rewrites/Translations on Targets**) keep the model the admin picked; prompt models no longer replace it (`use_prompt_models: false`).
- 2 new tests; no new migration.

## 2026-12-09 — Story-zip test matches the partial again

- User prompt: "bin/rails test test/controllers/story_animations_controller_test.rb:20 is broken".
- Commit `06f9c94` removed the visible picture count under each story zip. The test still expected it. It now checks that no count is shown and that the link's `aria-label` carries "دانلود ۱ تصویر". No app code changed, no migration.

## 2026-12-09 — Admins can set the model for each prompt

- User prompt: "admin should be able to edit the model used for each prompt".
- New optional `prompts.llm_model` (migration `20261209000001_add_llm_model_to_prompts`, **not run** — needs `bin/rails db:migrate`; `schema.rb` updated by hand).
- Prompt edit page: admin-only **Model** field with suggestions from the Ollama server model lists; blank = use the server's model as before. Editors see the model read-only. The prompts list and prompt page show the model.
- When a task is created, every request whose prompt has a model gets its own `model`. The task's model (and its rewrite/translation `llm_model`) becomes the first request's model.
- llmarkt submissions, the Ruby worker and the Go worker use the request's model, falling back to the task's.
- 5 new tests.

## 2026-12-04 — Publisher and feed admin pages redesigned

- User prompt: "redesign the publisher and feed pages in admin".
- **Publishers** list: summary tiles, search, quick filters by country and "missing Persian name", and per publisher its Persian name, flag, both hashtags, feeds (enabled/total) and articles with the newest one's age.
- New page per publisher: details, how its posts are tagged (Persian and English), feed/article/posted totals, and its feeds with the same inline controls as the feed list; "Add feed" starts a feed for that publisher.
- Feed list: each row names its publisher (with a warning when it has no Persian name); new publisher filter; search covers publisher names.
- Feed and publisher forms are laid out in sections, with breadcrumbs. The feed form previews the chosen publisher's hashtags; a feed added from a publisher's page starts with that publisher and its usual source.
- No migration.

## 2026-12-04 — Sortable admin lists

- User prompt: "all admin listings should be sortable".
- Paginated lists sort on the server across all pages (click a column header; again to reverse): Activity Log, Reports, Pending Edits, Tags. Shared code: `SortableList`.
- Lists shown whole sort in the browser (`sortable_header`): Users, Prompts, Skip Phrases, Publishers, the Analytics tables, the Dashboard tables, scheduled posts, story-zip downloads. Numbers with thousands separators now sort correctly.
- Lists that were already sortable are unchanged. Detail pages (one article, one task) are not listings and are left as they are.
- No migration.

## 2026-12-04 — Publishers, and Persian publisher hashtags

- User prompts: "the publisher_name hashtag should be in farsi when posting farsi posts"; "should we refactor the publisher out? it would make it easier to manage feeds too"; "let's do this and refactor current changes too".
- Publishers are now a table (`NewsPublisher`): English and Persian name, domain, home page, country. Each feed has one. The feed's source only says how it is fetched.
- New **Publishers** page in the admin; the feed form has a publisher choice. Left blank, a feed gets its publisher from the built-in catalogs, or one named after it at its own address.
- Persian posts and share buttons use the Persian publisher name in the hashtag (`#بی‌بی‌سی #انگلیس`); English keeps `#BBC_News #United_Kingdom`.
- The publisher name, domain and country constants in `Feed` and `NewsHelper` are gone.
- **Migration:** `create_news_publishers` creates the publishers and links every feed; it stops if any feed is left without one.
- The short link and the source in channel posts are separated by a blank line (tests updated).

## 2026-12-04 — Daily story zips instead of videos

- User prompts: "instead of creating gifs, zip all the images"; "for every image file add a text file containing the caption for that image".
- Each story bubble's daily file is now a zip of its story pictures (`StoryZip`, 01.jpg, 02.jpg… in story order) instead of an MP4.
- Next to each picture is its caption (01.txt, 02.txt…, UTF-8): the same text as the WhatsApp and Instagram posts (headline with hashtags, story text, short link, source), cut to Instagram's 2,200 characters. It is sent to the admin bot as a file named like `khabarestan-2026-12-02-1.zip`.
- The Persian front page shows each bubble's first picture with a download button. The admin page (now **Story Zips**) shows the same, with a download link, and counts downloads instead of plays.
- Videos made before this change are no longer shown on the site. Their files are removed after 30 days as before.
- ffmpeg is removed from the Docker image.
- No migration.

## 2026-12-03 — Short link in channel posts

- User prompt: "add the short link before the original news source so user can click on both".
- Posts on every channel end with our short link, then the original source (`PostLinks`). The short link is left out if the story isn't on the Persian site.
- No migration.

## 2026-12-03 — Short links

- User prompt: "i want to have short links from https://l.khabarestan.com/code and https://www.khabarestan.com/l/code where code is hexodecimal, each news in each language should have it's own short link which would be social media friendly".
- Every story has a permanent hexadecimal code per language (`ShortLink`), also existing stories. Share buttons and the copy button use it; the admin article page lists both.
- Set `short_base_url` in the credentials to use l.khabarestan.com (DNS and domain must point at the public service).
- No migration.

## 2026-12-03 — Story pictures and daily videos

- User prompts: "can we generate a picture of every story? and at 12 am we make an animation of all stories in the story group and send the animation file to the admin bot so admin can share it with others"; "one video for each bubble, the time can be configured in admin, allow admin to see the animations and views for each day, also publish it in main page too".
- Each new Persian story gets a tall picture (`StoryPicture`), kept for 3 days.
- Every day each story bubble becomes an MP4 (`StoryAnimationMaker`), sent to the admin bot and shown on the Persian front page. Over 50 stories becomes several parts. Files are kept for 30 days. `bin/rails bbc:story_animation` runs it by hand.
- **Story Videos** in the admin: time and time zone, videos and views per day, hide or retry a video.
- A video is hidden from the site if one of its stories is unpublished.
- New system packages in the Docker image: libvips and ffmpeg. New gem: ruby-vips. Vazirmatn font (OFL) added.
- **Migration:** `create_story_animations`.


## 2026-12-02 — Tag cloud

- User prompt: "can we have a Tag cloud page".
- New public page `/tags` (and `/en/tags`) with the 100 most used tags, bigger for more stories. Feed tags are left out. Refreshed every 10 minutes; linked from the footer and sitemap.
- Tests: 4 new. No migration.

## 2026-12-02 — Tag article links

- User prompt: "the article count in tags page should link to articles of that tag, we need links to both languages".
- Each tag's article count on the admin Tags page has **FA** and **EN** links to its public tag pages. Tags without articles have none.
- Tests: 2 new. No migration.

## 2026-12-02 — Anonymous article reports

- User prompt: "visitors should be able to report articles for moderation anonymously, but make sure bots and crawlers cannot abuse it".
- Article pages have a report form; editors review reports under **Reports** in the admin. Reports never change an article.
- Abuse protection (`ReportGuard`): single-use signed token, browser puzzle, honeypot, and limits per visitor, article and site. No IP address is stored with a report.
- The privacy page describes it in both languages.
- **Migration:** `create_article_reports`.

## 2026-12-02 — Tag renames stick

- User prompt: "admin should be able to edit a tag, the update should be versioned, so all future tags of previous value be updated to the latest value".
- Renaming a tag records the old name (`tag_aliases`). AI or manual tagging with an old name now uses the current tag.
- A tag can be merged into an existing one: type its name and tick **Merge if taken**.
- The migration also records past renames from the version history.
- Tests: 6 new. **Migration:** `create_tag_aliases`.

## 2026-12-02 — Fix 503s on the public site

- User prompt: "main website is giving 503 now, can we improve it?"
- Every public page loaded the full list of published stories from Solid Cache. Each web process now keeps one copy in memory (`StoryPool`), checked for changes every 30 seconds, and only one request rebuilds it at a time.
- New and edited stories can take about 30 seconds to appear in lists.
- Docker health check timeout raised from 5 to 10 seconds, so a short slowdown is less likely to take the site offline.
- Tests: 5 new. No migration.

## 2026-12-06 — Story zip picture is the download link

- User prompt: "the image itself should be clickable, we don't need a separate download button".
- In the daily story pictures section, clicking the card's picture downloads the zip; the separate button is gone. The picture count shows as small text under the title, and the link has an accessible label with the title and count.
- Tests: 1 updated. No migration.

## 2026-12-06 — Persian names under "تصویرهای خبرهای روز"

- User prompt: "under تصویرهای خبرهای روز only use the farsi names".
- The zip cards now read "<Persian publisher name> · <Persian feed name>" (e.g. "بی‌بی‌سی · جهان") instead of the English publisher and feed. A name with no Persian form falls back to English.
- Zips already made keep their stored name in the database, but the front page shows the feed's current Persian name for them, so nothing needs regenerating. New zips store the Persian name (it also appears in the Telegram caption).
- Tests: 2 new. No migration.

## 2026-11-29 — Pending edits: latest first

- User prompt: "pending edits should be sorted by latest edit first".
- The pending queue lists the most recently saved edit first (a resubmitted edit moves to the top). Its date column now reads **Last edited**.
- The same order applies to the next edit opened after a decision, and to the pending-edit lists on the review, translation and rewrite pages. The approved and rejected tabs are unchanged (latest reviewed first).
- Tests: 1 new. No migration.

## 2026-11-29 — Post approved translations

- User prompt: "after approving an edited translation, it should take user to the approved translation so user can post it / also add a button to post to all channels".
- Approving a translation edit now opens that translation. Approving a rewrite edit and rejecting any edit still move on through the review queue.
- The translation page has a new **📣 Post to all channels** button. It queues the translation on every enabled channel, on the usual posting schedule. It is disabled once every channel has the translation posted or queued.
- New route and action `post_to_all_channels`, using the existing `Publisher.post_to_all_channels`.
- Tests: 5 new, 1 updated. No migration.

## 2026-11-29 — Ruby 3.3.14

- Ruby upgraded to 3.3.14 (security release; fixes CVE-2026-132825, a critical remote code execution flaw in earlier 3.3 versions).
- Updated: `.ruby-version`, `.tool-versions`, `Dockerfile`, `README.md`, `config/deploy.yml`.

## [Unreleased]

### Changed — Story circles show a news picture

- User prompt: "in the stories, use the picture from the last store in the story with a picture inside the story circle".
- Each circle in the story bar now shows the picture of its newest story that has one, including the posted-on-Telegram circle.
- A circle with no picture, or whose picture fails to load, shows the feed initials (or the Telegram icon) as before.
- New helper `NewsHelper#story_circle_image_url`. It uses the already loaded story image URLs, so there are no extra queries.
- Tests: 3 new in `news_controller_test.rb`. No migration.

### Added — Tags under each item on tag pages

- User prompt: "in the tag listings, show the tags for each item under it, so tag listings link to eachother".
- Each story on a tag page now shows its tags under it, in the edition's language and in attachment order. Each tag links to its own tag page (`rel="tag"`). The page's own tag is shown as an active chip (`aria-current="page"`) and is not a link.
- New `TagGenerator.tag_records_by_article` loads the tags for every listed article in one query, so there is no per-item lookup.
- `news/_post_item.html.erb` takes optional `tags:` and `current_tag:` locals. The other lists (home, search, sidebar) don't pass them and are unchanged.
- `news_tag_list_cache_key` now takes the item tags and includes their versions, so renaming a tag shown under an item refreshes the cached list.
- New CSS: `.post-item .post-tags` (small wrapping chips) and `.tag-chip.active`.
- Tests: 1 new controller test, and the helper test is extended. Full suite: 848 runs, 0 failures. Rubocop clean. No migration.

### Changed — Tag pages fragment-cached

- User prompt: "can we also cache tag listing pages".
- The story list on `news/tag.html.erb` (count + story cards) is now one cached fragment, stored in Solid Cache in production. The story cards inside it are still cached one by one.
- New helper `NewsHelper#news_tag_list_cache_key` builds the key from the tag, the edition, the story count and a SHA-256 digest of each listed story's version, its article's version and its image URL. The fragment refreshes when a story is added, removed, edited or re-imaged, or when an article is tagged or untagged (`ArticleTag` touches the article). It also refreshes when the tag is renamed.
- Tests: 1 new in `news_helper_test.rb`. Full suite: 847 runs, 0 failures. Rubocop clean. No migration.

### Fixed — Translation slug overflowing the unique index

- User prompt: "PG::ProgramLimitExceeded: index row size 3448 exceeds btree version 4 maximum 2704 for index index_translations_on_slug (Api::LlmCallbacksController#create)".
- Cause: the slug was built from the whole `translated_title`. When the LLM returned a very long "title" (about 3.4 KB), the value was too big for Postgres's btree index, and saving the translation in the LLM callback failed.
- `Translation#computed_slug` now caps slugs at `Translation::SLUG_MAX_LENGTH` (120 characters), cutting at the last hyphen so words stay whole. Short titles produce the same slug as before. Existing slugs are unchanged.
- Tests: 2 new in `translation_test.rb`. Full suite: 846 runs, 0 failures. Rubocop clean. No migration.

### Changed — Admin dashboard redesign

- User prompt: "redesign admin dashboard".
- Header with a greeting and the time, a **Task queue** link, and **Fetch feeds now** (same `trigger_fetch` action as before).
- **Needs attention** strip lists only the problems that are present, each linking to a filtered list. It covers articles with errors, tasks that failed in the last 24 h, Telegram/social post errors, stale task claims, translations needing a manual edit, and edits awaiting review (or "My pending edits" for restricted editors). When there is nothing to show, it says "All clear".
- **Four KPI tiles** for the last 24 hours, each with the change from the previous 24 hours (arrow + number, not color alone): articles ingested, posts sent, story views and tasks completed. Each tile links to its list.
- **Activity · last 7 days**: grouped bars of articles ingested and posts sent per day. It has a legend, a hover/focus tooltip per day, a "Show as table" view, and no bar for days with zero.
- **Task queue** card shows pending and running counts, open tasks by kind (linked to the filtered task list) and the age of the oldest pending task.
- **Article pipeline** card shows each non-archived article status as a bar with its count, linked to the filtered article list. Errors are marked with an icon.
- The **recent articles** and **recent posts** lists now show the feed or channel and the age. Post titles use the Persian title (`dir="auto"`).
- The old big count cards are now a compact **All time** row at the bottom. Feeds and Channels are still hidden from editors.
- Works at phone width: KPI tiles stack and every card goes full width.
- `Admin::DashboardController` is rewritten (`ACTIVITY_DAYS`, `RECENT_LIMIT`, `PIPELINE_STAGES`). The daily buckets are computed in Ruby so they behave the same on SQLite and Postgres and follow the app time zone.
- Tests: 4 new in `admin/dashboard_controller_test.rb` (all clear, error articles listed under attention, 24 h KPI + recent list, editors don't see admin-only totals), and the render test is extended. Full suite: 844 runs, 0 failures. Rubocop clean. No migration.

### Added — Public tag pages

- User prompt: "clicking on the tags in the web, should list all the articles with that tag".
- New route `GET /tag/:id` (and `/en/tag/:id`) handled by `NewsController#tag` and rendered by `news/tag.html.erb`. It lists every published, non-archived story carrying the tag, from the same story pool and in the same order as the other lists. The page shows the tag's name in the edition's language, a count with Persian digits in the fa edition, a canonical URL, and `noindex` when there are no stories.
- `Tag#seo_param` builds the URL segment `"<id>-<english-slug>"` (ASCII-only for clean sharing), or just the id. A bare id or a stale slug redirects with 301 to the canonical one. Unknown tags render the site's 404 page.
- The tag chips on the story page are now links (`rel="tag"`). New `TagGenerator.tag_records_for` returns the Tag records behind `tags_for`.
- New UI strings `tag_title`, `tag_results`, `tag_empty` and `tag_description` for both editions.
- Tests: 5 new in `news_controller_test.rb` (chip links, only tagged published stories listed, English name, redirect/404, noindex when empty). Full suite: 840 runs, 0 failures. Rubocop clean. No migration.

### Changed — Analysis segment labels: 10% threshold, percent dropped when it doesn't fit

- User prompt: "ANALYSIS_LABEL_MIN_PERCENT can be 10 / if the percentage is not long enough, skip the percentage and just write the label when there is just room for that".
- `NewsHelper::ANALYSIS_LABEL_MIN_PERCENT` changed from 20 to 10. Segments below 10% show only the `title` tooltip.
- Each segment's text is now two spans, `.analysis-segment-name` and `.analysis-segment-percent`, inside a one-line wrapping box (24px tall, overflow hidden). When the label and percent don't fit together, the percent wraps to the hidden second line and only the label shows. When the label alone doesn't fit, it ends in "…". CSS makes this call from the segment's real width, so it adapts to each screen.
- Checked in a browser at 600px and 360px wide: the percent is dropped and long labels are shortened where needed. News controller tests updated (50/50 green). Rubocop clean.

### Added — Admins can reanalyze all articles

- User prompt: "as admin i like to schedule all article for reanalysis".
- New admin-only **↻ Reanalyze all** button on the admin articles page (`POST /admin/articles/reanalyze_all`, guarded by `require_admin!`; editors don't see the button). New rake task `bin/rails bbc:reanalyze` does the same work.
- Queues an analyze task for every non-archived article, whether or not it was analyzed before (`ArticleAnalyzer.reanalysis_candidates`). Articles that already have a pending or claimed analyze task are skipped, so clicking twice adds no duplicates.
- The tasks run at `ArticleAnalyzer::REANALYSIS_PRIORITY` (-1). The worker claims higher priority first, so new articles' rewrite, translate and analyze tasks (priority 0) are not held up by the backlog. `Task.enqueue_analyze` takes a new `priority:` argument (default 0).
- Old analyses stay visible until the new result replaces them. Analysis tags are only added, never removed.
- README updated. Tests: 4 new in `admin/articles_controller_test.rb` (queues all non-archived articles at low priority, a second click adds nothing, editors are refused, the button is shown only to admins). Full suite: 835 runs, 0 failures. Rubocop clean. No migration.

### Added — Analysis tags are added to the article's tags

- User prompt: "analysis can also have tags like example below, add them to article tags" (example: `"tags": [{"name_en": "French Politics", "name_fa": "سیاست فرانسه"}, ...]`).
- New `ArticleAnalyzer.apply(article, responses)` stores the analysis columns and attaches the returned tags in one transaction. The `analyze` task now calls it instead of `update!(process(...))`. `process` still returns only the column attributes.
- `ArticleAnalyzer.tag_pairs` accepts `{name_en, name_fa}` objects and also "فارسی | English" strings. It drops blank items, invalid items and duplicates (English names are compared case-insensitively), and keeps at most `TagGenerator::MAX_TAGS`.
- New `TagGenerator.attach(article, tag_pairs)` is the attach step split out of `store`. It resolves each pair through `Tag.resolve`, which reuses existing tags and fills in a missing name. It only adds tags and does **not** set `tags_generated_at`, so the separate `tag` task still runs. `store` now uses it.
- The default "analyze" prompt asks for up to 3 bilingual tags. This only applies to new seeds; prompts already in the database are unchanged.
- If the JSON is so broken that `extract_known_fields` has to be used, tags are not recovered.
- Tests: 3 new analyzer tests and 1 new task test (tags added, existing tag not duplicated, `tags_generated_at` untouched). Full suite: 832 runs, 0 failures. Rubocop clean. No migration.

### Changed — Analysis bar labels sit inside the segments; left stays left

- User prompts: "put the analysis-legend labels inside the segments, if segment is too small, don't put the label, just put it in the title" and "left is always left, even in RTL".
- The legend under each bar is gone. Each segment now shows its own label and percent in white text (the bar is now 24px tall). Segments under `NewsHelper::ANALYSIS_LABEL_MIN_PERCENT` (20%) show no text, only the `title` tooltip. All segments keep the tooltip, and the bar keeps its `aria-label`.
- The bars are set to `dir="ltr"`, so "left" is always on the physical left, even in the Persian (RTL) edition. The label text inside a segment keeps its edition's direction.
- Tests updated (labels inside segments, small segment has only a tooltip, bars are LTR). News controller tests: 50/50 green. Rubocop clean.

### Added — Public story page shows the AI analysis

- User prompt: "publish the analysis and reasoning in the web too".
- New partial `news/_analysis.html.erb`, rendered below the body of analyzed articles on the public story page. It shows two stacked bars with legends, one for political leaning (left, center, right) and one for content (factual, speculative). Under them is the reasoning in the edition's language, followed by an "automatic AI estimate, may be inaccurate" note. The Persian edition uses Persian digits and `٪`. If the Persian reasoning is missing, it falls back to the English one, marked `lang="en" dir="ltr"`.
- `NewsHelper#analysis_reasoning_for` and `#analysis_bar_segments` (zero-percent parts are left out), plus new `analysis_*` UI strings for both editions. The CSS lives in `layouts/news.html.erb`.
- The Markdown version of each story now includes the leaning and content percentages and the reasoning.
- Admin edits show up straight away, because `@article` is already part of the fragment-cache key.
- Needs `analysis_reasoning_fa`, so run migration `20261125000001` first.
- Tests: 5 new in `news_controller_test.rb`. Full suite: 828 runs, 0 failures. Rubocop clean.

### Added — Persian analysis reasoning (`farsi_reasoning`)

- User prompt: "also now beside english reasoning we have another field in the json called farsi_reasoning which is reasoning in farsi".
- New column `articles.analysis_reasoning_fa` (text). Migration `20261125000001_add_analysis_reasoning_fa_to_articles` was created but **not run**. Run `bin/rails db:migrate` before deploying this code. `schema.rb` was updated by hand.
- `ArticleAnalyzer.process` stores `farsi_reasoning` in `analysis_reasoning_fa`, or nil if the model leaves it out. The fallback `extract_known_fields` also picks up `farsi_reasoning`.
- The default "analyze" prompt now asks for `farsi_reasoning`. This only applies to new seeds. Prompts already in the database are not overwritten.
- Admin article analysis form: new right-to-left "Reasoning (Persian)" field, which the controller permits.
- Tests: 3 new analyzer tests. Analyzer, task, prompt and admin-articles tests: 95 runs, 0 failures. Verified with `raw` (30/65/5, 85/15, both reasonings stored). Rubocop clean.

### Fixed — Analyzer rejects LLM JSON with a broken trailing key

- User prompt: "@app/services/article_analyzer.rb cannot parse text from @raw2".
- Root cause: after the valid fields, the model added a broken key (`"farsi_رعایت: \""Polen ...`) with no colon and no value. After `escape_inner_quotes`, this became one long key with no value, so `JSON.repair` failed with "Colon expected at index 600".
- Fix: if `JSON.repair` also fails, `ArticleAnalyzer.extract_known_fields` now pulls `left`/`center`/`right`/`factual`/`speculative` and `reasoning` out of the quote-escaped text one by one. It still raises `ArgumentError` when none of the numeric fields is found.
- Tests: 1 new regression test in `article_analyzer_test.rb`. Analyzer tests 13/13 green. `raw2` now parses to 5/85/10 and 95/5. Rubocop clean.

### Fixed — Sentry breadcrumbs crashed LLM callbacks (`ArgumentError: unknown keyword: :extra`)

- User prompt: "fix the sentry breadcrumbs — ArgumentError: unknown keyword: :extra (ArgumentError) ⋄ Api::LlmCallbacksController#create".
- Root cause: sentry-ruby 7.3.0 `Sentry.add_breadcrumb` takes a `Sentry::Breadcrumb` object and forwards its options to `Hub#add_breadcrumb(breadcrumb, hint: {})`, which rejects `extra:`. `ArticleAnalyzer` called it with a string message plus `extra:`. The error was raised inside the analysis path (only when Sentry is initialized, i.e. in production), so `Api::LlmCallbacksController#create` rescued it and returned 422, and the LLM result was lost.
- Fix: the three breadcrumb calls in `ArticleAnalyzer` (`process`, `parse_json`, `parse_json: extracted JSON`) now go through the new shared `SentryBreadcrumb.record` (see the refactor entry below), which builds a `Sentry::Breadcrumb` and passes it to `Sentry.add_breadcrumb`.
- This supersedes the earlier "Fixed a pre-existing crash" note in the json-repair entry below, which described the `Sentry.add_breadcrumb("message", extra:)` form as correct. It is not.
- Tests: 1 new regression test in `article_analyzer_test.rb` asserts the breadcrumbs are `Sentry::Breadcrumb` objects with no keyword options. Analyzer, LLM callback controller and `SentryBreadcrumb` tests: 18 runs, 0 failures. Rubocop clean on the changed files. Verified with Sentry initialized (no DSN, nothing sent) that `ArticleAnalyzer.process` returns results. No migration.

### Fixed — Analyzer rejects LLM JSON with unescaped quotes inside a string

- User prompt: "json.repair cannot parse @testfile" (the file held a reasoning value containing `("Selenskyj")` with bare double quotes).
- Root cause: the model put unescaped `"` characters inside the `reasoning` string. Strict `JSON.parse` failed, and `JSON.repair` failed at the first inner quote ("Colon expected"), so the analysis raised `ArgumentError`.
- Fix: `ArticleAnalyzer.parse_json_object` now runs `escape_inner_quotes` before `JSON.repair`. A quote only closes a string when the next non-space character is `,` `}` `]` or `:` (or the text ends). Any other quote inside a string is escaped. Valid JSON never reaches this step, since strict parsing runs first.
- Tests: 2 new in `article_analyzer_test.rb` (the failing response now parses; valid JSON passes through `escape_inner_quotes` unchanged). Analyzer tests 12/12 green. Full suite result is in the session summary. Rubocop clean.

### Changed — IP location now comes from our relay service (credentials key `ip_location_api_url`)

- User prompt: "fetch location information from https://relay.codehospital.com/api/v1/locations?ip=90.7.152.142 instead of ipwho.is — put url in credentials".
- `ArticleView.fetch_country_from_service` calls `AppCredentials.ip_location_api_url` with `?ip=<address>` (URL-encoded) instead of `ipwho.is`. It reads `country` and `city` from the `data` object of the response (`{ "success": true, "data": { ... } }`). Timeouts are unchanged (3 s).
- New credentials key `ip_location_api_url` (`AppCredentials.ip_location_api_url`). It was added to the real encrypted credentials as `https://relay.codehospital.com/api/v1/locations`, and listed in `config/credentials.example.yml`, the readme credentials table and the `bbc:credentials` optional keys. When it is unset, `location_for_ip` makes no lookup and caches nothing.
- The public privacy page (EN and FA) no longer names ipwho.is as the processor; it says "our own geolocation service".
- Tests: `test/test_helper.rb` points the lookup at a fixed fake URL (`IP_LOCATION_TEST_URL`) so tests never read real credentials. `GuestEditsControllerTest` stubs that URL and expects the `data` shape. Full suite: 817 runs, 0 failures. Rubocop clean on the changed files.
- Verified live: `ArticleView.location_for_ip("90.7.152.142")` returns `["France", "Antony"]`.

### Added — Sentry breadcrumbs for inbound API, callback and IP-geolocation data

- User prompt: "use it where we are processing data received from api, or callbacks, like ip locations".
- `ArticleView.geolocate_ip` records a breadcrumb for each lookup: cache hit, service lookup, concurrent cache read, or failure (warning level, with the error class and a truncated message). The IP address itself is not recorded, since it is personal data.
- `Api::LlmCallbacksController#create` records the verified callback's task id, key, job id, status and output length. The LLM output text is not recorded.
- `Api::TasksController#complete` records the task id, kind, model and response keys (not the response content). `#mark_failed` records the task and the worker's error (warning level, truncated).
- `Api::TelegramAdminController#webhook` records the update id and the callback button data. Telegram user details are not recorded.
- Breadcrumbs go through `SentryBreadcrumb.record`. No behaviour change: they are no-ops until Sentry is initialized.
- Tests: the existing API controller, article analyzer and breadcrumb tests pass (66 runs, 0 failures). There is no dedicated `ArticleView` geolocation test, so that path is covered only by the existing tests and rubocop. Rubocop clean on the four changed files. No migration.

### Changed — Shared `SentryBreadcrumb` helper

- User prompt: "can we refactor record_breadcrumb out and use it everywhere it makes sense?"
- The private `ArticleAnalyzer.record_breadcrumb` moved to a new `SentryBreadcrumb` module (`app/services/sentry_breadcrumb.rb`). `SentryBreadcrumb.record(message, category:, data:, level:)` builds the `Sentry::Breadcrumb` object, with defaults `category: "app"` and `level: "info"`.
- It is used by all three `ArticleAnalyzer` breadcrumb calls. No other app code records breadcrumbs. The worker (`worker/`) has none and is a separate Ruby app that does not load `app/services`, so it was left alone.
- Tests: new `test/services/sentry_breadcrumb_test.rb` (2 tests) for the object form, the custom fields and the defaults. No behaviour change.

### Changed — Analyzer uses json-repair when the model's JSON is malformed

- User prompt: "use json-repair in parse_json when parsing fails".
- `ArticleAnalyzer.parse_json` now tries strict `JSON.parse` first and falls back to `JSON.repair(..., return_objects: true)` (the `json-repair` gem, already in the Gemfile). Trailing commas, unquoted keys and similar LLM mistakes are recovered instead of failing the task. Only when repair also fails does it raise `ArgumentError`, as before.
- Repaired output that is not a JSON object raises `ArgumentError`. Non-numeric split values (for example a repaired array) are treated as missing, so they fall back to the default split.
- Fixed a pre-existing crash: the `Sentry::Breadcrumb.new(..., extra:)` call in `parse_json` raised `ArgumentError: unknown keyword: :extra` on every analysis, so no article could be analyzed. It now uses the same `Sentry.add_breadcrumb("message", extra:)` form as the rest of the service.
- Tests: 2 new (repair of trailing comma and unquoted keys; non-numeric values treated as missing); the 4 existing `parse_json` tests pass again. No migration.

### Changed — English site title in the top bar

- User prompt: "in english version, site title is khabarestan".
- The English edition's top-bar logo text said "World News"; it now shows the site name "Khabarestan" (`news_ui(:site_name)`). The Persian top bar is unchanged.

### Added — Source and country hashtags on shared posts

- User prompt: "when sharing posts add hashtags of the source feed and country at the end of first line".
- The first line (the title) of every channel post now ends with `#<publisher> #<country>`, e.g. `📢 <b>عنوان</b> #BBC_News #بریتانیا`. Applies to Telegram, Bale/custom (plain and HTML), WhatsApp, Instagram and TikTok (TikTok's title is shortened so the hashtags always fit its 90-char limit). In HTML posts the hashtags sit outside the bold title.
- The website share buttons (Telegram, WhatsApp, X) put the same hashtags after the title; the English edition uses the English country name (`#United_Kingdom`).
- New `ShareHashtags` service. Country comes from the feed's source (`Feed::SOURCE_COUNTRY_CODES`: bbc→GB, nyt→US, adhocnews/heise/germannews→DE, australianews→AU, israelnews→IL, france24/lemonde/lefigaro→FR); Persian names in `Country::NAMES_FA` (IL follows the existing `Country::NAMES` naming, "فلسطین"). Articles without a feed get no hashtags.
- No migration needed. Tests: `ShareHashtags` unit tests, Telegram first-line test, TikTok title updated.

### Added — Latin share link for Persian stories; fix X (Twitter) cards

- User prompt: "every farsi news page should have also a latin share link; also when sharing the links in twitter, it doesnt create the usual overview".
- Every Persian story page now shows an ASCII-only share link (`/news/a-<english-article-slug>`) under the share buttons. In the Persian edition `/news/a-<slug>` now serves the translated story (same page, canonical still the Persian URL) instead of the untranslated English article; the English edition is unchanged.
- All share buttons (X, Telegram, WhatsApp, Facebook, LinkedIn, copy/native share) now share the Latin URL — percent-encoded Persian URLs are what broke X's card crawler.
- `og:image`/`twitter:image` are forced to absolute `https://` URLs (feeds sometimes give `http://` or protocol-relative images, which drops the card).
- No migration needed; uses the existing `articles.slug`.

### Added — Per-channel footer

- User prompt: "every channel should have it's own footer that is appended to the channels, prefill with current footer".
- New `telegram_channels.footer` column, editable on the channel form (new channels are prefilled with `follow @mychannel for more`; blank means no footer). It is appended after the article link in every post to that channel: Telegram, Bale/custom (HTML-escaped where the format is HTML), WhatsApp, Instagram captions and TikTok descriptions. The footer is counted in the length budget, so the body is truncated rather than the footer.
- The migration backfills each existing channel with what was hard-coded before, so posts look the same: Telegram `follow <channel_id> for more`; Bale/custom the same only for `@username` channel ids; WhatsApp/Instagram/TikTok none.
- Behaviour change: the hard-coded "follow … for more" line is gone from `TelegramPoster` and `BotApiPoster`; a channel created without a footer now posts none.
- **Deploy note:** migration `20261115000001_add_footer_to_telegram_channels.rb` must be run (not run by me; `db/schema.rb` was updated by hand).
- Tests: model, controller and poster tests for the footer.

### Added — Terms of Use and Privacy Policy pages

- User prompt: "add terms and privacy pages".
- New public pages `/terms` and `/privacy`, in Persian at the root and in English under `/en/` (`NewsController#terms` / `#privacy`, views `news/terms` and `news/privacy`). They use the normal site layout, language switch and sidebar.
- The pages are written for a project run by its editors, not a company: no company name, country, governing law, court, GDPR citations or regulator are mentioned. (First draft named Aralel GmbH / Aachen / German law; removed at the user's request: "this is not a company website and has nothing to do with aachen or germany".)
- The privacy text describes what the app really does: server logs, reading statistics (country and city from the IP address via ipwho.is, IP not stored with the view; the IP cache is admin-only), search keywords, correction suggestions (name, e-mail, phone, IP), Sentry, the jsDelivr CDN, and no tracking cookies on public pages.
- Footer: links to both pages next to the copyright line. Both pages are in `sitemap.xml`.
- New optional credential `contact_email`, shown on both pages as the contact for privacy requests and copyright notices, hidden when unset. Added to `credentials.example.yml` and `bbc:credentials`.
- **These are drafts, not legal advice.** Have them reviewed. Retention periods are described in general terms because the app does not delete data on a schedule.
- Tests: `test/controllers/legal_pages_test.rb`.

### Changed — More settings moved from env vars into credentials

- User prompt: "either create a sample credentials file or fill in placeholders for missing values in credentials, all env variables should be in credentials".
- New credentials: `legacy_api_on_public` (was env `LEGACY_API_ON_PUBLIC`), `rails_log_level` (was `RAILS_LOG_LEVEL`) and `rails_max_threads` (was `RAILS_MAX_THREADS` for the database pool). The env vars are no longer read, and were removed from `docker-compose.yml`.
- **Deploy note:** `docker-compose.yml` used to default `LEGACY_API_ON_PUBLIC` to on. To keep `/api/*` answering on the public host, add `legacy_api_on_public: true` to the production credentials (`bin/rails credentials:edit`). Without it, that is now off.
- `config/credentials.example.yml` now lists every key with a placeholder, and explains the few things that must stay in the environment (`RAILS_MASTER_KEY`, `RAILS_ENV`, `APP_ROLE`, `PORT`, `WEB_CONCURRENCY`, `PIDFILE`, Puma's thread count, and the separate worker program). `bin/rails bbc:credentials` also reports the three new keys.
- The real `credentials.yml.enc` was not changed.

### Added — Posting to WhatsApp, Instagram and TikTok

- User prompt: "we want to also be able to post to whatsapp and instragram and tiktok".
- Three new channel providers on `TelegramChannel`: `whatsapp`, `instagram` and `tiktok`. They use the same queue, pacing, delivery log, per-feed autopost targets and admin screens as Telegram and Bale. `TelegramChannel#poster` picks the poster for each provider.
- `WhatsappPoster`: WhatsApp Business Cloud API. Sends the image with the text as caption, or the image followed by the text when the text is too long, or text only. The recipient can be a phone number or a group ID. Free-form messages only reach people who messaged the business number in the last 24 hours.
- `InstagramPoster`: Instagram Graph API image post (create a media container, wait until it is ready, publish it). Articles without an image fail on Instagram.
- `TiktokPoster`: TikTok Content Posting API photo post (direct post). It refreshes the access token from the stored refresh token on every post and saves a rotated refresh token. It picks the most public privacy level the account allows. Articles without an image fail on TikTok.
- New public endpoint `GET /media/articles/:id/image` (`ArticleImagesController`) serves an article's stored lead image from our own host. TikTok needs this because it only pulls images from verified domains. It refuses hosts that resolve to internal addresses, non-image responses, and images over 10 MB.
- Shared helpers: `SocialPostText` (plain-text post body) and `MetaGraphApi` (Graph API client; the token is sent in the `Authorization` header and never appears in error messages).
- New columns `telegram_channels.account_id`, `client_key` and `client_secret` in migration `20261111000001_add_social_provider_fields_to_telegram_channels`. `schema.rb` was updated by hand. **The migration has not been run: run `bin/rails db:migrate`.** `client_secret` is excluded from version history and is never shown on the edit form; leaving it blank keeps the saved secret.
- Admin channel form: help text for each provider, plus fields for the WhatsApp phone-number ID and the TikTok client key and secret. The channel list shows WhatsApp, Instagram and TikTok icons.
- Tests for the three posters, the image endpoint, the model validations and the admin form. README updated.

### Fixed — `bbc:backfill_feed_tags` failed with "unknown attribute `tag_id`"

- The user reported that `bin/rails bbc:backfill_feed_tags` raised `ActiveModel::MissingAttributeError: can't write unknown attribute 'tag_id'`.
- Cause: `feeds.tag_id` had been added to `20261105000001_create_tags` after that migration was already applied to the development database. Rails never re-runs an applied migration, so the column was never created.
- Fix: `20261105000001_create_tags` is restored to the version that was applied, and `feeds.tag_id` moved into a new migration, `20261105000002_add_tag_to_feeds`. `schema.rb` is at version `2026_11_05_000002`. **Run `bin/rails db:migrate`, then `bin/rails bbc:backfill_feed_tags`.**

### Changed — Feed tags are ordinary tags

- User prompt: "the channel tags should be just like normal tags, it's not a special case".
- Each feed now has its own regular `Tag`, linked through `feeds.tag_id` (added to the not-yet-run `20261105000001_create_tags` migration; `schema.rb` updated). The tag is named "BBC News · World" in English and "BBC News · جهان" in Persian, or has no Persian name when the feed has none.
- `Article` attaches its feed's tag when the article is created (`after_create`). Tagging errors are reported to Sentry and never stop ingestion. The tag can be edited, renamed or removed in admin like any other tag. If it is deleted, the feed is detached from it and the feed's next article recreates it.
- New `bin/rails bbc:backfill_feed_tags` gives existing articles their feed's tag.
- Removed the special handling of the feed tag: `NewsHelper#feed_tag_label`, the extra feed tag added on the public story page and its link to the feed page, and the read-only feed badge on the admin article card. Tags are shown in the order they were attached (`Article#ordered_tags`).
- `TagGenerator.tagged?` and `untagged_candidates` now rely only on `tags_generated_at`, so an article that has only its feed tag is still sent for AI tagging.

### Added — Editable bilingual article tags

- User prompt: "how can admin or editor edit the tags? each tag should have both languages / how do we edit article tags?"
- Before this change, AI tags existed only in `Rails.cache` (30-day TTL), were Persian only, and could not be edited.
- New `tags` table (`name_fa`, `name_en`, each unique) and `article_tags` join table (`Tag`, `ArticleTag`, both tracked by PaperTrail). New `articles.tags_generated_at` column marks articles the AI tagger has already processed. Migration `20261105000001_create_tags`, with `schema.rb` updated by hand. **The migration has not been run.**
- AI tagging asks for "Persian | English" pairs (the default `tag` prompt was updated). The parser also accepts the old Persian-only lists. New tags are matched to existing tags by either name, and a missing name is filled in. AI tagging never removes tags an editor added.
- **Admin → Tags** (new menu item): search tags, filter those missing a translation, add, edit both names, and delete (which removes the tag from every article). It shows how many articles use each tag.
- New **Tags** card on the admin article page. It shows the feed (the default tag, read-only) and the article's tags, with buttons to remove a tag and a form to add one (Persian and/or English name, with suggestions from existing tags).
- Permissions: admins and editors whose edits need no approval can edit tags (`User#can_edit_tags?`). Editors whose edits need approval can only view them.
- The public story page shows tag names in the edition's language (the feed tag is still first). Tags without a name in that language are hidden on that edition.
- `bin/rails bbc:import_cached_tags`: one-off task that copies tags from the old cache into the database.
- 21 new tests (Tag model, TagGenerator, Admin::TagsController, Admin::ArticleTagsController, plus updates to the existing ones).

### Changed — Admin feeds page redesign

- User prompt: "redesign admin feeds page".
- Four summary tiles at the top: total and enabled feeds, enabled feeds with a fetch schedule, enabled feeds that autopost, and total and posted articles.
- The ten "Seed … Feeds" buttons are now one "Seed feeds" dropdown. It is built from `Admin::FeedsController::SEED_METHODS` and shows how many feeds each source already has.
- The filters are in one toolbar: status as a button group, the category select, the source pills, a "Reset" link, and a new instant search box (new `table_filter` Stimulus controller). The search matches name, Persian name, source, category and URL, and it re-applies itself when a Turbo Stream replaces or removes a row.
- The table is more compact. One "Feed" cell holds the name, Persian name, source and category badges, and a clickable URL. "Articles" shows how long ago the newest article was published, in red after 3 days without one. "Posted" has a progress bar. Status is an on/off button. Row actions are Fetch, Edit and a ⋯ menu (view articles, public feed page, open RSS source, delete with a confirmation).
- Shows an empty state when no feed matches the filters.
- Per-feed article counts and newest-article times now come from one grouped query each, instead of one query per row.
- No migrations. 3 new controller tests; 760 tests green, rubocop clean.

### Fixed — Admin sidebar logo opened the admin dashboard instead of the public site

- User prompt: "root_path is admin_root in admin?!".
- The "Khabarestan" logo in the admin sidebar linked to `root_path`, which is `/`. When the admin UI runs on its own host (`admin.khabarestan.com`), `/` is the admin dashboard, so the logo opened the admin dashboard in a new tab instead of the public site.
- The logo now uses `portal_route(:root)`. This gives `/` when the admin and public site share a host, and the absolute public URL (`https://www.khabarestan.com/`) when they are on separate hosts.
- New regression test in `SplitHostsTest`.

### Added — Source feed is every story's default tag

- User prompt: "every news can have multiple tags, default tag should be the feed it was taken from".
- Each story page lists the feed the story came from as its first tag, for example "BBC · جهان". The tag is always present, even when the story has no AI tags yet, and it links to that feed's page.
- The AI topic tags still follow it. An AI tag with the same text as the feed tag is not repeated.
- The feed tag is also included in the page's `article:tag` meta tags, the JSON-LD `keywords`, and the "Tags" line of the `.md` version of the story.
- No migrations. AI tags are still stored in the cache, and the feed tag is built from the article's feed when the page loads.

### Changed — Posted news shown first, with its own story

- User prompt: "always show posted news above unposted news / also create a separate story line for posted news".
- "Posted" means the article has a translation with a `TelegramPost` in status `posted`. The check uses the article, so a later refinement of a posted translation still counts as posted.
- The news site lists posted stories before unposted ones on the homepage, category pages, feed pages, the "latest news" sidebar and search results. Within each group, the newest stories still come first.
- The hero is filled from posted stories first. Unposted stories fill it only when fewer than three stories have been posted.
- Posted news is its own story in the existing story bar: a single "تلگرام / Telegram" bubble with blue rings and a Telegram icon, placed first in the row. It pages through every story posted in the last 24 hours, newest first, from all feeds.
- Those stories no longer appear in their feeds' bubbles. A feed whose fresh stories were all posted gets no bubble of its own.
- Follow-up prompt: "posted_stories should be it's own story line, not a separate story container". The first version added a second story row. It was replaced by this single bubble.
- The "seen" state of the posted bubble is stored under the key `posted`. Feed bubbles still use their feed id, so existing visitors keep their seen state.
- RSS, sitemap and `llms.txt` still use plain newest-first order.
- No migrations.

### Added — Admin can cancel a scheduled Telegram post

- User prompt: "admin should be able to cancel an schedule post".
- New `PATCH /admin/telegram_posts/:id/cancel` and a "Cancel" button (with confirmation) on each row of the Scheduled tab and on the post's detail page.
- Cancelling sets the new `cancelled` status instead of deleting the row, so Autoposter does not queue the same translation again. A manual "post" reuses the cancelled row and queues it again.
- Only `pending` posts can be cancelled. The update is conditional, so a post that a delivery sweep has just claimed (`sending`) or sent is left alone and the admin sees a notice.
- Cancelled posts appear in the History tab (new status filter and grey badge).
- No migrations: `status` is a plain string column.

### Added — Le Monde and Le Figaro as feed sources; France 24 images allowed

- User prompt: "add feeds from https://www.lemonde.fr/en/about-us/article/2026/03/27/le-monde-rss-feeds_6751860_115.html and https://www.lefigaro.fr/rss".
- New `lemonde` source (`Feed::LEMONDE_FEEDS`, 8 feeds: top headlines, international, France, economy, culture, science, environment, opinion) and `lefigaro` source (`Feed::LEFIGARO_FEEDS`, 61 feeds covering every section on the page). Every Le Figaro URL was checked to return RSS. The Le Monde page itself returned 402 to the fetch, so its feed list was not read from the page. These URLs follow the English RSS pattern and each returned XML. Check the list against the page before relying on it.
- Excluded: the Le Figaro student feed (`etudiant.lefigaro.fr`), which returns 403, and Le Monde's `sport` feed, which returns 404.
- Each feed has a Persian name (`name_fa`). Each source has its own fetcher (`LemondeFeedFetcher`, `LefigaroFeedFetcher`), `SOURCE_INFO` entry, idempotent `seed_*` method, `FETCHER_CLASSES`/`SEED_METHODS` routing, and an admin seed button.
- `ArticleImageFetcher::ALLOWED_HOSTS` now includes France 24, Le Monde and Le Figaro. Without this, their stories render without lead images. This also fixes the France 24 images from the previous change.
- Seeded feeds have no `fetch_hour`, so they are not auto-fetched until scheduled. The 61 Le Figaro feeds are a heavy catalog, so stagger them across hourly slots if you schedule them.
- 739 tests green (new: idempotent seeds, host and Persian-name checks, admin seeds, publisher attribution). rubocop and zeitwerk clean. No migrations.

### Added — France 24 (English) as a new feed source

- User prompt: "add feeds from https://www.france24.com/en/rss-feeds".
- New `france24` source: `Feed::FRANCE24_FEEDS` holds the 12 section feeds on that page (World, Europe, France, Africa, Middle East, Americas, Asia/Pacific, Business/Tech, Sports, Culture, Earth, Health). Every URL was checked to return 200 `application/rss+xml`. Each feed has a Persian name (`name_fa`).
- `France24FeedFetcher` (SSRF allowlist `www.france24.com`), `FeedIngestor` routing, `SOURCE_INFO` entry "France 24", `Feed::SOURCES`, `seed_france24_feeds!` (idempotent), an admin "Seed France 24 Feeds" button, and `SEED_METHODS` entry. Seeded feeds have no `fetch_hour`, so they are not auto-fetched until scheduled.
- 734 tests green (new: idempotent seed, URL/host and Persian-name check, admin seed, publisher attribution). rubocop and zeitwerk clean. No migrations.

### Added — Persian name for feeds, used in the stories

- User prompt: "every feed should also have a farsi name which is used in the stories".
- New `feeds.name_fa` column (migration `20261101000001_add_name_fa_to_feeds.rb`, `schema.rb` updated by hand, **not run** — run `bin/rails db:migrate` on deploy). Editable in the admin feed form ("Persian name") and shown next to the name in the feed list. `NewsHelper#feed_display_name` returns it on the Persian edition and falls back to `name` when blank (existing feeds keep working until given a Persian name) and on the English edition.
- Used in the story bar labels, the story viewer header (`story_viewer_json`) and the feed page heading/title. Test added.
- Existing seeded feeds (BBC, NYT, etc.) have no Persian name yet; they fall back to their English name until one is entered.

### Added — Persian name for feeds, used in the stories

- User prompt: "every feed should also have a farsi name which is used in the stories".
- New `feeds.name_fa` column (migration `20261101000001_add_name_fa_to_feeds.rb`, `schema.rb` updated by hand, **not run** — run `bin/rails db:migrate` on deploy). Editable in the admin feed form ("Persian name") and shown next to the name in the feed list. `NewsHelper#feed_display_name` returns it on the Persian edition and falls back to `name` when blank (existing feeds keep working until given a Persian name) and on the English edition.
- Used in the story bar labels, the story viewer header (`story_viewer_json`) and the feed page heading/title. Test added; 730 tests green, rubocop clean.

### Changed — logo centred in the top bar

- User prompt: "put the logo-box in the center".
- The top bar is now a three-column grid (`.topbar-row`): date at the start, logo centred, language toggle and social icons at the end. On mobile the date is hidden with `visibility` (not `display`) so the logo stays centred. No tests affected; no migrations.

### Changed — logo in the top bar, search in the menu row

- User prompt: "in the web move the logo-box to the topbar / move the search-bar left of mainmenu in the same row / make sure it's all good in mobile view".
- The masthead is gone: the logo now sits at the start of the top bar (smaller), next to the date. The separate search bar is now part of the main menu row, at its far end (the left in Persian), as a compact input with a search-icon button.
- Mobile (<576px): the top bar shows only the logo and the language toggle (date and social icons hidden); the menu wraps and the search drops to its own full-width row under it. Checked in a 390px-wide frame in Chrome.
- 729 tests green, rubocop clean. No migrations.

### Changed — top bar categories ranked by recent news volume

- User prompt: "primary_nav_categories should be the categories with most news in last 30 days, sorted by quantity".
- `NewsHelper#primary_nav_categories` now picks the 5 categories with the most stories published in the last 30 days (`PRIMARY_NAV_WINDOW`), busiest first, instead of the fixed list (`PRIMARY_NAV_CATEGORIES` removed). Ties and categories without recent news keep the canonical order; everything else stays in the "More" dropdown. Computed from the page's existing story pool, no extra queries. No migrations.

### Changed — story bar opens an Instagram-style viewer, last 24 hours only

- User prompt: "i want the stories to open like instagram or facebook stories, showing news page by page, it should only be there for news from past 24 hours".
- Bubbles in the feed bar are now buttons that open a full-screen story viewer (inline script in `news/_feed_stories.html.erb`, no new dependency). Each feed's news from the last 24 hours (`NewsController::STORY_WINDOW`) is shown page by page: image, category, title, short text and a "Read the full story" link. Segmented progress bars, auto-advance after 7 s, tap/click the sides (or arrow keys) to go back/forward, hold to pause, Esc or the X to close, and it rolls on to the next feed at the end. Navigation follows the reading direction (right side goes back in Persian). With reduced-motion set it does not auto-advance.
- Feeds with no news in the last 24 hours no longer appear in the bar (the bar is hidden when none qualify); older news is never in the viewer. A bubble turns grey once its latest story was viewed (localStorage). The viewer header links to the feed's page (`/channel/:feed_id`), which still lists all of that feed's stories.
- Tests updated/added in `news_controller_test.rb`; 728 tests green, rubocop clean. No migrations.

### Added — story-style feed bar

- User prompt: "create a story style bar at the top treating each feed as a profile".
- New bar under the masthead (all public news pages that load the site chrome): one round bubble per feed that has published stories, most recently active first, scrolling sideways. The avatar shows the publisher's initials (`feed_initials`) in the category colour; the label is the feed name. A gradient ring means the feed posted in the last day (`STORY_BAR_FRESH_WINDOW`), grey otherwise.
- Each bubble links to a new feed page `/channel/:feed_id` (`/en/channel/:feed_id`), served by `news#index` as a flat list of that feed's stories (no 10-day cut-off there). A feed with no published stories gives the in-app 404.
- Fixed: the earlier top-bar "More" label shared the `:more` UI key with the section "more ›" links and was silently overwritten; it now uses `:menu_more`.
- Tests added in `news_controller_test.rb`; 726 tests green, rubocop clean. No migrations.

### Changed — shorter top bar with a "More" dropdown

- User prompt: "there are too many categories in the top bar, redesign it".
- The top bar now shows Home plus five primary categories (Breaking, World, Politics, Business, Technology; `NewsHelper::PRIMARY_NAV_CATEGORIES`). The other twelve move into a "More" (بیشتر) dropdown, a plain `<details>` element (no JS). "More" is highlighted when the current category is inside it. The bar no longer scrolls sideways. The footer still lists every category.
- Test added in `news_controller_test.rb`. No migrations.

### Changed — front page hides news older than 10 days

- User prompt: "don't show news older than 10 days in frontpage, unless there not 10 news".
- `NewsController#index` (homepage and category pages) leaves out stories published more than 10 days ago (`FRONT_PAGE_MAX_STORY_AGE`). If fewer than 10 stories (`FRONT_PAGE_MIN_STORIES`) are that fresh, it shows the 10 newest instead, so the page is never nearly empty. The age is the article's `published_at` (falling back to `created_at`). Sidebar, search, RSS, sitemap and story pages are unchanged.
- Tests: two new cases in `news_controller_test.rb`. 723 tests green; rubocop clean. No migrations.

### Added — landing page on api.khabarestan.com with processed-task stats

- User prompt: "api should also host a landing page, maybe showing stats of processed api".
- `ApiLandingController` + `ApiStats`: "/" on the API host (`/api` when there is no separate API host, so it never shadows the portal's root, even while `LEGACY_API_ON_PUBLIC` is on). Public, no sign-in, aggregates only (no models, servers, errors or hostnames): tasks processed all-time / 1h / 24h / 7d, 24h success rate, average claim-to-complete time, queue waiting / in flight, completed by kind, a 7-day per-day chart, and the endpoint list with the auth each one needs. Same data as JSON with `format: :json`. Cached 30s.
- Tests: `api_landing_controller_test.rb` and a root-ownership case in `split_hosts_test.rb`. 721 tests green; rubocop and zeitwerk clean. No migrations.

### Docs — Coolify compose deploy can't reach the Coolify Postgres

- User prompt: admin log showed `PG::ConnectionBad: could not translate host name "bhphyox7kxvmflxzk0hqw55x" to address`.
- The `database_url` host is the Coolify database's internal container name, which only resolves on Coolify's shared network. A Docker Compose app runs on its own network. Fix (Coolify UI, no code change): **Connect To Predefined Network**, with the app and database on the same server. Documented in the readme's split-domains setup. Not hardcoded as an external network in `docker-compose.yml`, so the file still works on plain servers.

### Added — www as the canonical public host, and a worker status page on worker.khabarestan.com

- User prompt: "public gets www.khabarestan.com / worker should get worker.khabarestan.com with stats outside login and more details after login".
- **www:** `app_base_url` is now `https://www.khabarestan.com`. When split, the bare domain (or the www twin, whichever isn't canonical) 301-redirects to `app_base_url`, keeping the path and query, and production host authorization allows it. In Coolify, assign both domains to `public`. The Caddy override redirects at the proxy too (`PUBLIC_DOMAIN_ALIAS`).
- **Worker status page:** the `worker` service now runs `bin/rails server` (with a healthcheck) and starts the pollers in-process (`AppRole.web_server_runs_pollers?` is true for `worker`). The page is on the new `worker_base_url` host, or `/worker` without it. `WorkerStatusController` + `WorkerStats`:
  - Public view: overall status, per-poller health (OK / Failing / Stalled / Not running) and last run, queue / Telegram / ingestion counts.
  - Signed-in view (own sign-in, `WorkerSessionsController`, same `User` accounts): poller errors, durations, counts and hosts; open tasks by kind; pending by model; stale claims; in-flight and recently failed tasks (links to the admin host via the new `admin_route` helper); Telegram delivery errors; process info.
  - `status.json` returns the same data. The page refreshes every 30s and is `noindex`.
- `BackgroundPollers` records a heartbeat per sweep in `Rails.cache` (Solid Cache, shared across containers, no migration) and reports `health`.
- The split is now never applied in development (`AppHosts.split?`). Credentials are shared across environments, and with `admin_base_url` set, local admin pages would otherwise 404. The mailer only uses the admin host when split.
- New tests: `worker_status_controller_test.rb`, plus www/worker cases in `split_hosts_test.rb` and `app_hosts_test.rb`. 717 tests green; rubocop and zeitwerk clean. No migrations.

### Changed — compose has no built-in proxy (Coolify deploy)

- User prompt: pasted failed Coolify deploy ("dependency admin failed to start … unhealthy"), then "please do" to the Caddy proposal.
- `docker-compose.yml` no longer includes Caddy (Coolify runs its own proxy on 80/443; assign each domain to its service on port 80 there). Services now `expose` port 80. Caddy moved to `docker-compose.caddy.yml`, an override for plain servers: `docker compose -f docker-compose.yml -f docker-compose.caddy.yml up -d --build`. Readme updated.
- The `admin` crash itself is not diagnosed yet — needs the container's logs (suspects: `RAILS_MASTER_KEY` unset in Coolify, `database_url` unreachable, missing admin bootstrap credentials).

### Fixed — tests 404'd on every admin page once `admin_base_url` was in the real credentials

- User prompt: pasted failure `Admin::TelegramPostsControllerTest ... Expected response to be a <2XX: success>, but was a <404: Not Found>`.
- The test environment decrypts the real credentials, so adding `admin_base_url` booted the test app split across domains (admin routes only on the admin host, no `/admin` prefix). `test_helper.rb` now blanks `AppHosts.admin_base_url` / `configured_api_base_url` (same approach as llmarkt and the Telegram bot) and redraws routes; split-mode tests opt in with `stub_split_hosts`. 707 tests green.

### Added — public / admin / API split across domains, run as separate docker compose services

- User prompt: "split the app between admin and public so we have two web apps in docker compose with each one having a separate domain, so admin would be admin.khabarestan.com but still be the same monolithic ruby on rails app". Agreed: Caddy in compose, `/admin/*` 301-redirects to the admin host, admin drops the `/admin` prefix, the pollers get their own worker service, the API gets `api.khabarestan.com`, guest edit links stay public, hosts come from credentials, the database stays external Postgres, and only compose is set up (Kamal untouched).
- New `docker-compose.yml` + `Caddyfile`: one image, services `public` (khabarestan.com), `admin` (admin.khabarestan.com), `api` (api.khabarestan.com) and `worker` (no domain, `bin/rails pollers:run`), behind Caddy with automatic TLS and a www → apex redirect. `admin` runs `db:prepare`/`db:seed` and the others wait for it to be healthy.
- New `APP_ROLE` env var (`AppRole`: `all` (default) / `public` / `admin` / `api` / `worker`) and new `admin_base_url` / `api_base_url` credentials (`AppHosts`). Every route is still drawn in every container (so admin pages can link to the portal), but each section only matches on its own host and in a container whose role serves it; anything else is a 404. With `admin_base_url` unset nothing changes: admin stays under `/admin` on one host (dev, tests, existing deploys).
- With the split on: the admin UI lives at the root of the admin host (helper names unchanged), `/cable` is admin-only, and `/admin(/*)` on the public host 301-redirects to the admin host, keeping the query string. `LEGACY_API_ON_PUBLIC=1` (the compose default) keeps `/api/*` answering on the public host until the worker, llmarkt and the Telegram webhook have moved.
- Admin links to the portal (article index/show, analytics) and the guest edit link field now use the public host (`portal_route` helper / `AppHosts.public_url_options`). Password-reset mail links use the admin host. llmarkt callback URLs and `telegram_admin:set_webhook` use `api_base_url` (falling back to `app_base_url`). Production host authorization allows all three hosts.
- The three in-process pollers (`feed_fetch_scheduler.rb`, `telegram_autopost_scheduler.rb`, `article_image_scheduler.rb`) are consolidated into `BackgroundPollers` + `config/initializers/background_pollers.rb`. Under `bin/rails server` they still start for `APP_ROLE=all`; the new `bin/rails pollers:run` task runs them in the worker service.
- New tests: `test/controllers/split_hosts_test.rb`, `test/services/app_hosts_test.rb`. 707 tests green; rubocop and zeitwerk clean. No migrations.
- Deploy notes: set the three `*_base_url` credentials, point DNS at the server, then move the worker's `APP_URL` and re-run `telegram_admin:set_webhook` before setting `LEGACY_API_ON_PUBLIC=0`. Admins sign in again once, because sessions are now host-only on the admin domain.

### Fixed — guest edit form submissions rejected with `InvalidAuthenticityToken` ("null origin")

- User prompt: pasted production log of `POST /edit/:token` failing with 422 `ActionController::InvalidAuthenticityToken` (browser returned a 'null' origin).
- The guest edit page sent `Referrer-Policy: no-referrer` (header + `<meta name="referrer">`), which makes browsers send `Origin: null` on the form POST, so Rails' origin-based CSRF check rejected every submission.
- Switched both to `same-origin`: the magic-link token still never leaks to other sites (no Referer cross-origin, external links keep `rel="noreferrer"`), and same-origin POSTs carry a real Origin again. CSRF origin checking stays enabled.

### Changed — article images are stored at ingestion and resolved in the background, not fetched in visitors' requests (migration: `20261018000006_add_image_url_to_articles`)

- User prompt: "why is ArticleImageFetcher called in news show? shouldnt the image be prepared when the news was made?" → "go ahead".
- New `articles.image_url` and `articles.image_resolved_at`. When a feed entry is ingested, its own image (`media:thumbnail` / `media:content` / image `enclosure`; audio/video enclosures ignored) is saved immediately.
- New `ArticleImageResolver` upgrades each article to the source page's `og:image`, keeping the feed image when there is none or the fetch fails. It works newest first, 30 per run, fetching up to 6 pages at a time. Runs every 2 minutes from the new in-process poller `config/initializers/article_image_scheduler.rb` and from `bin/rails bbc:resolve_images` (cron/backfill; `RETRY_MISSING=1` re-queues articles still without an image). Each article is claimed with a conditional `UPDATE`, so the two can run together. Fills use `update_columns` (no PaperTrail noise).
- `ArticleImageFetcher.call` / `call_many` now only read the stored image, with no HTTP and no threads. The news index, story, search, category, sidebar and RSS pages and the admin translation edit page no longer download source pages. Not-yet-resolved articles still show an image the old 1-week cache already held. Telegram and Bale posters use `call(…, resolve: true)` to resolve a fresh story before sending.
- The backfill reuses the old cache's values, so already-looked-up articles aren't fetched again.
- Run `bin/rails db:migrate` on dev/prod (not run here), then `bin/rails bbc:resolve_images` once to backfill.

### Added — analysis model is configurable per Ollama server (migration: `20261018000005_add_analyze_models_to_ollama_servers`)

- User prompt: "under ollama_servers, admin should be able to pick the analysis model too".
- New **Analysis models** field on the Ollama server form (one per line or comma-separated) and an **Analysis models** column on the server list.
- The AI bias/fact `analyze` task now runs on the first enabled server's first analysis model (`OllamaServer.pick_for_analysis`). This applies everywhere analysis is queued: new-article ingestion, the article **Re-analyze** button, bulk analyze, "analyze missing" and `bin/rails bbc:analyze`. Rewrites keep using the rewrite model.
- If no server lists an analysis model, analysis falls back to the rewrite model exactly as before, so nothing changes until an admin fills the field in.
- Run `bin/rails db:migrate` on dev/prod (not run here).

### Added — single-use / multi-use magic links, and IP + location recorded on guest edits (migration: `20261018000004_add_usage_mode_and_ip_to_edit_links`)

- User prompt: "the magic link can be single use or multiple use by multiple people, user's ip should be recorded and matching location be displayed too".
- When creating an edit link you choose **Multiple use** (default; any number of people, each with their own name/email/phone, until it expires or is revoked) or **Single use** (spent by the first saved submission). A spent link shows status "used" with the time, and then behaves like any unavailable link. The spend is atomic, so two simultaneous submissions can't both succeed, and an invalid submission doesn't spend the link. The submitter still sees their thank-you page.
- Guest pending edits now record the submitter's IP address and the country/city it resolves to (via the existing cached `IpGeolocation` lookup also used for page views). The review page shows "🇩🇪 Aachen, Germany • IP …" and the Pending Edits list shows the location under the guest's name. Local/private IPs and failed lookups show "Unknown location"; a failed lookup never loses the edit.
- The consent checkbox now mentions the IP address and its location. Geolocation HTTP calls (`ipwho.is`) now use 3-second timeouts, which also protects page-view tracking from hanging.
- Run `bin/rails db:migrate` on dev/prod (not run here), after the previous edit-links migration.

### Added — magic links for editing a single article (migration: `20261018000003_create_edit_links`)

- User prompt: "we also need to be able to make magic links for editing just a single article, editor will enter their name, email and phone number and submit their edit, which will go to pending edits for approval".
- Admins and reviewers (editors without "Edits need approval") create links in a new **Edit links** section on the article page: optional note (who it's for), validity of 1, 7 (default) or 30 days, copyable URL, status (active / expired / revoked), number of edits received, and a **Revoke** button. Restricted editors can't create or revoke links.
- The public page `/edit/:token` (no login) shows the original story and the article's live Persian title/body in an editable form, plus required name, email, phone and a consent checkbox (Aralel GmbH may store the details to process the edit). Submitting creates a guest `PendingEdit` that waits in **Pending Edits** like any other; nothing goes live until approved. Resubmitting with the same email updates the same pending edit.
- `PendingEdit.author` is now optional; guest edits store `guest_name`/`guest_email`/`guest_phone` and the `edit_link`. The review page shows "Name (guest)" with a mail link, phone and the link's note. After approval the history credits "Name (guest)". Contact details are only visible to reviewers.
- Safeguards: unknown, revoked and expired links all return the same 404 page; the page sends `no-referrer`, `no-store`, `noindex` headers and is disallowed in `robots.txt`; submissions are rate-limited (10/hour per IP) and have a honeypot field.
- Run `bin/rails db:migrate` on dev/prod (not run here).

### Added — admin-editable skip phrases for feed ingestion (migration: `20261018000002_create_skip_phrases`)

- User prompt: "admin can edit a list of phrases that would make an article get skipped".
- New admin-only page `/admin/skip_phrases` (sidebar **Skip Phrases**) to add, enable/disable and delete phrases. Each phrase is matched against either the entry **title** or its **URL**.
- Replaces the hard-coded `Article::IGNORE_TITLE_PREFIXES` / `IGNORE_URL_KEYWORDS`. The migration inserts those old values, so behaviour is unchanged until an admin edits the list. `db/seeds.rb` also seeds them.
- Behaviour changes: matching is now case-insensitive, and the skip reason in a single-feed fetch report now reads `title contains skip phrase "…"` / `URL contains skip phrase "…"`.
- Phrases are cached (invalidated on every change) so ingestion doesn't query once per entry. Changes apply to the next fetch; already-ingested articles are not removed. Changes are tracked in the activity log.
- Run `bin/rails db:migrate` on dev/prod (not run here).

### Added — article-level edit history timeline (no migrations)

- User prompt: "yes please" (build a single edit history for an article).
- The article page (`/admin/articles/:id`) has a new **Edit history** section: one newest-first timeline across all of the article's translations and rewrites, built by the new `ArticleEditHistory` service. It lists saved changes (who, when, word diff of title/body/content, plus other changed fields) and edit-approval proposals (pending, approved or rejected, with author, reviewer, note and a link to the review page).
- AI worker / system changes are hidden by default (a count is shown); the **Include AI / system** toggle shows them. An approved proposal appears once, not duplicated by the version its approval created.

### Added — edit approval workflow for restricted editors (migration: `20261018000001_create_pending_edits`)

- User prompt: "some editors can directly edit news, but some others need their update to be aproved by regular editors or admin, once they make an edit it goes into a list of edits pending aproval where admin/editor can see the changes and approve it".
- New **Edits need approval** checkbox on users (`users.requires_edit_approval`, default off; ignored for admins). The users list shows a "needs approval" badge.
- When a restricted editor saves a Translation (title/body) or Rewrite (content), the live record stays as it is. The change is stored as a `PendingEdit` (only the changed fields, plus a snapshot of the values they edited against). Resubmitting updates the same pending edit, and the edit form pre-fills it. The save button reads "Submit for approval".
- New `/admin/pending_edits` queue (sidebar **Pending Edits**, with a count badge) with Pending / Approved / Rejected tabs. The review page shows a word-level diff (new `TextDiff` service, no gem) and a side-by-side view, and warns when the live text changed after submission. It links to other pending edits on the same record. **Approve & publish** applies the change, with the PaperTrail version attributed to the author. **Reject** discards it. Both take an optional note. After a decision, the reviewer goes straight to the next pending edit.
- Reviewers are admins and editors without the flag. Restricted editors see only their own edits (**My Edits**) and can withdraw them while pending. Translation/Rewrite show pages flag edits that are awaiting approval.
- `PendingEdit` is tracked by PaperTrail and linked from the activity log.
- Run `bin/rails db:migrate` on dev/prod (not run here).

### Added — admin view of scheduled channel posts and posting history (no migrations)

- User prompt: "admin should be able to see scheduled channel posts, also it's history".
- `/admin/telegram_posts` now has two tabs: **Scheduled** (default) groups pending/sending posts per channel in the exact order `Publisher` delivers them (sending first, then priority desc, then oldest), with queue position, priority, last post time, and an estimated delivery window based on `Autoposter`'s 25–40 min pacing; disabled channels are flagged as paused. **History** lists posted and failed posts with status filter counts, sortable columns, and inline error messages.
- Both tabs filter by channel. New `PostingSchedule` service computes the queue + estimates.
- Added the missing `/admin/telegram_posts/:id` show page (channel, article/translation links, timestamps, error, message content). The dashboard "Posts sent" card now opens the History tab.

### Changed — logo switched to `khabarestan_icon.jpeg` (globe + news page + signal); Telegram handle restored to `@khabarestan`

- Regenerated all `public/` icons (icon.png, favicon-32.png, apple-touch-icon.png, icon-maskable.png, logo.png, icon.svg) from `khabarestan_icon.jpeg` on a white rounded tile (the source has an off-white background, so a tile keeps it legible in dark UI areas). PWA `background_color` is now white; `theme_color` stays navy.
- Reverted the accidental `@realbbcfarsi` handle in `TelegramPoster`, `update.rb` and its test back to `@khabarestan`.

### Changed — new "خ" letterform logo (`letterform_logo.jpeg`) used everywhere

- Generated `public/icon.png` (512), `favicon-32.png`, `apple-touch-icon.png` (180), `icon-maskable.png` (safe-zone padded for PWA), `logo.png` (128, in-page) and `icon.svg` from the supplied image.
- Public masthead/footer, admin topbar/sidebar, login and password-reset pages now show the logo instead of the "KH" box / 📡 emoji; favicons and apple-touch icon declared in every layout; Open Graph/JSON-LD fall back to `/icon.png` (already the case); PWA manifest uses the maskable icon and navy `#09233e` theme/background colours.
- Telegram/Bale channel avatars must still be set manually in BotFather / Bale (use `public/icon.png`).

### Changed — project rebranded from "BBC Farsi" to Khabarestan (خبرستان, khabarestan.com)

- Removed every BBC Farsi / BBC Persian / بی‌بی‌سی فارسی reference from public site copy, meta descriptions, llms.txt, JSON-LD, masthead/footer logo (now "KH" + خبرستان), admin UI, password-reset mailers, PWA manifest, worker, prompts, readme, credentials example, deploy config and tests.
- Default Telegram follow handle is now `@khabarestan`; Ruby module renamed `Bbcfarsi` → `Khabarestan`; Kamal service/image/volume and DB names renamed to `khabarestan*` (rename the existing storage volume / production DB on the server before the next deploy, or keep the old names in `config/deploy.yml`).
- BBC remains only as an ingested news *source* (feeds, source labels), not as branding.

### Added — news pages made SEO, social and LLM friendly (no migrations)

- User prompt: "make the news pages social media friendly, llm friendly, seo friendly".
- **SEO**: search results are `noindex, follow`; category pages get a unique meta description; the homepage/category use the lead story's image as `og:image`; `sitemap.xml` now lists category pages (with hreflang) and Google News tags (`news:news`) for stories from the last 2 days; skip-to-content link and `<main id>` landmark.
- **Social**: every page now emits `og:image`/`twitter:image` (+ alt) with a site-icon fallback (large card only when a real lead image exists); article pages have share buttons (Telegram, WhatsApp, X, Facebook, LinkedIn) and a copy-link / native-share button.
- **LLM**: each story has a Markdown twin at `/news/:slug.md` (`/en/news/:slug.md`), advertised via `<link rel="alternate" type="text/markdown">`; `/llms.txt` lists the latest articles (fa + en) with `.md` links; NewsArticle JSON-LD gained `articleBody`, `wordCount`, `thumbnailUrl`, `isBasedOn` (original source) and `speakable`.
- **Feeds**: RSS 2.0 at `/feed.xml` and `/en/feed.xml`, advertised via `<link rel="alternate">` and wired to the topbar RSS icon.
- New `text/markdown` MIME type (`config/initializers/mime_types.rb`). 608 tests green.

### Changed — all app configuration moved to Rails credentials (ENV no longer read; no migrations)

- User prompt: "move all the env variables to rails credentials and document it".
- New `AppCredentials` (`app/services/app_credentials.rb`), the single reader for app config. `Llmarkt`, `MailerConfig`, `AdminBootstrap`, `TelegramAdminBot` and `SentryConfig` dropped their ENV fallbacks and read credentials only. Blank values count as unset.
- Settings that used to be ENV-only are now credentials: `worker_api_token` (worker API bearer token, `Api::BaseController`), `ollama_url` (admin debug-curl panels) and `database_url` (production `config/database.yml`). `config/environments/production.rb` (`app_base_url` host) and `config/initializers/required_env.rb` (bootstrap admin check) read credentials only.
- Kamal: `config/deploy.yml` / `.kamal/secrets` now pass only `RAILS_MASTER_KEY`. `WORKER_API_TOKEN` and `DATABASE_URL` were removed.
- New `config/credentials.example.yml` template listing every key, replacing `.env.example` (deleted). New `bin/rails bbc:credentials` lists which keys are set or missing, never printing values, and exits non-zero when a required key is missing.
- ENV is still read only for runtime/boot knobs: `RAILS_MASTER_KEY`, `RAILS_ENV`, `PORT`, `RAILS_MAX_THREADS`, `WEB_CONCURRENCY`, `PIDFILE`, `RAILS_LOG_LEVEL`, `CI`. The standalone worker (`worker/`, `worker-go/`) and the legacy `update.rb` keep their own env config.
- **Action needed before deploying:** add `worker_api_token` (all envs) and `database_url` (production) with `bin/rails credentials:edit`. Before this change they were read only from ENV. Then run `bin/rails bbc:credentials` to confirm.
- Docs: readme config section rewritten (credentials table, migration note, Docker/Kamal, llmarkt/Telegram/mail/Sentry sections), plus `worker/README.md`, `worker-go/README.md` and `worker_design.md`.
- Tests: new `stub_credentials(**values)` helper in `test_helper` (restored in teardown). Credential tests rewritten, plus a new `AppCredentialsTest`.

### Added — AI bias / fact analysis of the original article (migration `20261015000001` — **not run**; dev needs `bin/rails db:migrate`, prod applies it via `db:prepare` on deploy)

- User prompt: "check original news with ai to see if it's left leaning news or right leaning news? also if it's about things that has happened in the past in reality or it's especulation about the future? we want this to be visible to admin, this should happen before rewriting and translation, admin can edit these percentages". Answers to the follow-up questions: split percentages plus a short AI reasoning; run in parallel with the rewrite; display only; show on the article list and show page, translation pages, and Telegram admin notifications; backfill existing articles.
- New `articles` columns: `bias_left_percent`, `bias_center_percent`, `bias_right_percent`, `factual_percent`, `speculative_percent`, `analysis_reasoning`, `analysis_status`, `analyzed_at`. The model validates that each split sums to 100. Edits are tracked by paper_trail.
- New `ArticleAnalyzer` service and a DB-backed `analyze` prompt. The prompt asks for a JSON answer, and the parsed splits are clamped and normalized to 100. The prompt is seeded on first use if an existing DB lacks it.
- New `analyze` Task kind, targeting the Article. It never changes `article.status`; progress is tracked in `article.analysis_status`. Complete, fail, requeue and abort are all handled. New `Task#article` helper, now used by the llmarkt job tag and the task views. `FeedIngestor` queues analyze alongside rewrite for every new article. A failed analyze enqueue never blocks the rewrite.
- Admin: **AI analysis** card on the article page with an edit form and Analyze/Re-analyze. "Bias / Facts" badge column on the articles and translations lists. Badges plus an edit link on the translation show/edit pages. Bulk **Analyze** action and **⚖ Analyze unanalyzed** backfill button. Analyze tasks appear in the article's task list and in the task search.
- Telegram admin-bot notifications include the leaning and fact/speculation lines once an article has been analyzed.
- New `bin/rails bbc:analyze` backfill task.
- Fix: `Task#requeue!` (retrying a task) no longer resets the target status of read-only `feature`/`tag` tasks. Previously, retrying a tag task flipped its completed translation back to "pending".

### Added — Telegram admin bot: post to all channels at once, and post to the top of the queue (migration `20261013000001` — **not run**; dev needs `bin/rails db:migrate`, prod applies it via `db:prepare` on deploy)

- User prompt: "telegram bot should also allow news to be posted to all channels at once, also right now the news is put the end of queue, it should also be possible to put the news at the top of the queue".
- New `telegram_posts.priority` column (default 0). `Publisher.deliver_pending!` now sends the highest priority first, then oldest; `post_to_channel(..., front: true)` sets a priority above everything queued on that channel (also re-prioritises an already-queued post). New `Publisher.post_to_all_channels`.
- Admin bot buttons: `📢 انتشار در همه کانال‌ها` and `⏫ همه کانال‌ها (ابتدای صف)` on the main menu (several channels), `⏫ انتشار در ابتدای صف` (single channel), and a `⏫ ابتدای صف` button next to each channel in the picker. New callbacks `postfirst`, `postall`, `postallfirst`.

### Added — channel posts include the article image (no migrations)

- User prompt: "when posting news to channels, it should also send the image".
- `TelegramPoster` and `BotApiPoster` resolve the article's lead image via `ArticleImageFetcher` and send it with `sendPhoto`. The message is the caption when it fits in 1024 chars; otherwise the photo goes alone, followed by the full text message.
- Best-effort: if the photo is rejected (or the article has no image) the news still goes out as text only.

### Changed — channels from any Telegram-compatible provider; feeds autopost to any set of channels (migrations `20261003000001`–`20261003000003` — **not run**; dev needs `bin/rails db:migrate`, prod applies them via `db:prepare` on deploy)

- User prompt: "allow adding channels from all compatible providers with Telegram api".
- **Providers** replace the Telegram/Bale `platform` switch from the Bale entry below. That work hadn't been migrated or shipped anywhere, so its two migrations were reshaped in place rather than stacked. `TelegramChannel::PROVIDERS` has three options:
  - `telegram`: `api.telegram.org`, HTML.
  - `bale`: `tapi.bale.ai`, plain text.
  - `custom` ("Other Telegram-compatible API"): any messenger whose bot API answers `<base>/bot<token>/sendMessage`.
- New channel columns: `provider` (default `telegram`), `api_base_url`, `custom_provider_name`, `message_format` (`html`/`plain`).
  - A custom provider requires all three of the base URL, provider name and message format.
  - `api_base_url` must be http(s) and is stored without a trailing slash. On Telegram or Bale it optionally overrides the official endpoint, e.g. for a self-hosted Telegram Bot API server.
  - The message format is only configurable for custom providers; the presets are fixed.
  - New helpers: `#effective_api_base_url` and `#effective_message_format`. `#display_name` / `#persian_display_name` add the provider as a suffix, e.g. "(Bale)" or a custom provider's own name.
- **`BotApiPoster`** replaces `BalePoster` and sends for every non-Telegram provider via HTTParty.
  - It uses the channel's base URL, and sends plain text or HTML (`parse_mode: "HTML"`, bold title, escaped).
  - It truncates to the 4096-char limit. In HTML mode it shrinks the *raw* body until the escaped text fits, so an `&amp;` is never cut in half.
  - Errors name the provider and never include the bot token.
  - `TelegramPoster` now passes `url: channel.effective_api_base_url` to the client.
- **Feed autopost is now a set**: a new `feed_autopost_channels` join table (unique per feed+channel) replaces `feeds.autopost_telegram_channel_id` (and the never-shipped `autopost_bale_channel_id`).
  - The migration copies existing assignments into the join table, then drops the column. Its `down` restores one channel per feed (the lowest id).
  - `Feed#autopost_target_channels` holds the set; `#autopost_channels` is the subset that's enabled with Autopost on; `.autoposting` matches feeds with any link.
  - Deleting a channel or feed deletes its links.
  - `/admin/feeds` replaces the per-platform selects with one inline switch per channel (a hidden blank lets "uncheck all" clear the set), and the edit form uses checkboxes. `PATCH /admin/feeds/:id/autopost_channel` takes `autopost_target_channel_ids[]`; an unknown id leaves the set unchanged.
- **Telegram admin bot**: the publish button names every enabled provider, e.g. "کانال‌های تلگرام و بله و <custom>". Built-in providers are listed first, then custom ones by name. Picker rows show each channel's provider suffix.
- Admin channel form: Provider select, plus a "Provider details" section (provider name, API base URL, message format). The channel list shows the provider and any endpoint override.
- 572 tests green: new `BotApiPosterTest`, `CreateFeedAutopostChannelsTest` (migration down→up round-trip on the disposable test DB, rolled back), and provider/custom coverage across `TelegramChannel`/`Feed`/`Autoposter`/`TelegramPoster`/`TelegramAdminNotifier`/both admin controller tests. Older single-channel autopost tests were rewritten to the new API. `rubocop`/`zeitwerk:check` clean.

### Fixed — `db/schema.rb` was missing the unique index on `telegram_posts (translation_id, telegram_channel_id)` (migration `20261003000003` — **not run**; dev needs `bin/rails db:migrate`, prod applies it via `db:prepare` on deploy)

- User prompt: "fix the issue" (the schema drift flagged after the Bale work).
- Migration `20260716000001` added `index_telegram_posts_on_translation_and_channel` (plan2.md M-4), but `db/schema.rb` was never updated. Two consequences: (1) the test database, which is built from `schema.rb`, never had the index, so nothing tested the duplicate-post race protection `Publisher#claim_post!` relies on; (2) any database **created from `schema.rb`** (a fresh `db:prepare`/`db:schema:load`, such as a first production deploy via `bin/docker-entrypoint`) marked every migration as run *without* creating the index, so concurrent posters could double-queue the same translation+channel there.
- `db/schema.rb` now declares the index. I checked every other `add_index`/`t.references` in `db/migrate` against `schema.rb` by hand; this was the only drift.
- New migration **`20261003000003_ensure_unique_index_on_telegram_posts`** repairs databases that are missing the index. It does nothing where the index already exists. Where it's missing, it first collapses duplicate translation+channel rows (keeping the `posted` row, otherwise the oldest), because duplicates would stop the unique index from being created. Then it adds the index. `down` does nothing: the index belongs to the original migration, and deleted duplicates can't be restored.
- Tests: new `TelegramPostTest` asserts the **database itself** raises `RecordNotUnique` for a duplicate that skips validation, so `schema.rb` can't drift from the index again unnoticed. New `EnsureUniqueIndexOnTelegramPostsTest` runs the migration's code against the disposable test DB inside a rolled-back transaction, covering: no-op when present, dedupe keeping the posted row, dedupe keeping the oldest row, other channels untouched. 560 tests green; `rubocop` clean.

### Added — Bale (bale.ai) channels, integrated with the Telegram admin bot (migrations `20261003000001`, `20261003000002` — **not run**; dev needs `bin/rails db:migrate`, prod applies them via `db:prepare` on deploy)

- _Superseded before release by the provider/join-table entry above: the `platform` column, `BalePoster` and the per-platform `autopost_bale_channel_id` slot described below never shipped. The behaviour carries over (Bale posts plain text, admin bot integration)._

- User prompt: "the same as we have telegram channels, we have to have bale.ai channels, also integrated in the telegram bot".
- **Bale channels live in the existing `telegram_channels` table** with a new `platform` column (`telegram` default / `bale`). Bale's Bot API is Telegram-shaped (bot token + chat id + `sendMessage`), so Bale reuses all the existing plumbing without duplicating it: the `Publisher` queue-then-deliver flow, `Autoposter` pacing (25-40 min per channel), the `TelegramPost` log, the enable/autopost toggles, and paper-trail auditing. `TelegramChannel` gains `PLATFORMS`, `telegram`/`bale` scopes, `#display_name` / `#persian_display_name` (Bale channels get a "(Bale)" / "(بله)" suffix), `#accepts_autopost?`, and `#poster`, which picks the sender. Changing a channel's platform is blocked while feeds autopost to it.
- **New `BalePoster`** posts to `https://tapi.bale.ai/bot<token>/sendMessage` with HTTParty. It sends **plain text** because Bale has no `parse_mode`, so TelegramPoster's `<b>` HTML would show literally. The body is truncated to fit Bale's 4096-character limit. The footer advertises the Bale channel's own `@username`, or is left out for numeric ids. Failures raise `BalePoster::Error` with Bale's `description` but never the URL, which contains the bot token. It deliberately doesn't use telegram-bot-ruby, whose strict response types could raise *after* a successful send. `Publisher#deliver` now calls `channel.poster` instead of hardcoding `TelegramPoster`.
- **Per-feed Bale autopost**: new `feeds.autopost_bale_channel_id`, next to `autopost_telegram_channel_id`, so a feed can autopost to one Telegram channel and one Bale channel at the same time. Each slot only accepts a channel of its own platform. `Feed#autopost_channels` returns the gated channels, and `Feed.autoposting` matches either slot. `Autoposter.post_translation` / `run_all` now queue for every autopost channel. Deleting a Bale channel nullifies feeds pointing at it.
- **Telegram admin bot integration**: the "📤 publish" button and channel-picker submenu now include enabled Bale channels, labelled "Name (بله)". The submenu button reads "کانال‌های تلگرام و بله" when both platforms are enabled, or "کانال بله" when only Bale is. If the only enabled channel is a Bale channel, it's a one-tap button. Tapping a Bale channel queues through the same `Publisher` path.
- Admin UI: the Channels page has a Platform column (sortable) and a Platform select on the form. `/admin/feeds` has a "Bale autopost" inline picker column and an "Autopost to (Bale)" field on the edit form; the Telegram picker now lists only Telegram channels. The inline `PATCH /admin/feeds/:id/autopost_channel` updates only the slot(s) present in the request. Translation/article/dashboard/posts views show "(Bale)" on Bale channels.
- Fix found along the way: the Feeds "Posted"/"Posted %" columns now count **distinct posted articles**. They used to count `TelegramPost` rows, so a story sent to two channels counted twice and could push "Posted %" past 100%.
- 554 tests green (27 new: `BalePosterTest`, `Admin::TelegramChannelsControllerTest`, plus `TelegramChannel`/`Feed`/`Autoposter`/`TelegramAdminNotifier`/`Admin::FeedsController` coverage). `rubocop`/`zeitwerk:check` clean.

### Added — Australian News + Israel News sources, and a big expansion of German News (no migrations)

- **`australianews` source** (user prompt: "use available rss feeds from https://rss.feedspot.com/australian_news_rss_feeds/"). Of Feedspot's 45 listed outlets, `Feed::AUSTRALIANEWS_FEEDS` keeps the 15 that (a) serve a working feed and (b) sampled as an actual news outlet rather than a syndication scraper, satire site, or content mill — every candidate's real entries were fetched and read on 2026-09-20 before deciding, not just probed for a 200. National mastheads (ABC News, SBS News, Sydney Morning Herald, The Age, Canberra Times, Brisbane Times, WAtoday, The West Australian, PerthNow), one business title (Business News), one opinion outlet (Crikey), and four regional/hyperlocal papers (The GC Minute, Werribee News, Alice Springs News, Goulburn Post). Rejected and why (full detail in the catalog's own comment): News.com.au/9News/Herald Sun/NT News have no reachable feed URL (404s or a cookie-check redirect `FeedFetcher` can't follow); "Perth Herald"/"Sydney Sun" are syndication-scraper feeds whose entries are reposted wire copy (some literally credited to `abc.net.au`) with mangled whitespace-padded titles; Cairns News's feed works but its actual headlines are conspiracy-adjacent; 16 News/Independent Australia/IBTimes AU/Kalkine Media/The Shovel are respectively an advocacy blog, a polemic opinion outlet, a tabloid aggregator, a stock-promotion content mill, and satire; Tasmanian Times/Tech Business News/Australian Newsagency Blog/Ozzie News return 403/SSL errors.
- **`israelnews` source** (user prompt: "...https://rss.feedspot.com/israel_news_rss_feeds/"). Deliberately the smallest catalog here — 4 of Feedspot's 18 listed outlets (Haaretz, Globes, Israel National News, The Jerusalem Post). Every other translatable source in this app (BBC/NYT/Ad Hoc News/heise/German News) is English or German, and `Prompt`'s "translate" prompt is written and tuned specifically for English-to-Farsi, so Hebrew/Russian input was excluded on that basis even where the feed works: Davar (Hebrew) and Cursorinfo/Vesty (Russian-language editions for Israel's Russian-speaking readership) all have working feeds but were left out for language, not availability. Hamodia/Maariv/Israel News Agency/DEBKAfile are unreachable (403/404/SSL) even after trying known alternate URLs, including Davar's separate English edition. The Jerusalem Post's Feedspot-listed URL 308-redirects to a lowercase path (`FeedFetcher` doesn't follow redirects) — used the working lowercase URL directly.
- **`germannews` grew from 28 to 50 feeds** (user prompt: "https://www.tagesschau.de/infoservices/rssfeeds / https://www.swr.de/~rss/swraktuell/index.xml / https://www.br.de/service/br-rss-feeds-100.html / https://www1.wdr.de/global/feeds100.html / https://www.ndr.de/service/.../rssndr101.html"): 7 more tagesschau topic feeds beyond the existing front-page one (Inland, Ausland, Wirtschaft, Wissen, Investigativ, Faktenfinder, Regional), SWR Aktuell, BR24 Nachrichten, 6 WDR feeds (overview + 3 NRW regions + Wissen + Kultur), and 7 NDR feeds (4 Bundesland editions + Info + Sport + Kultur). WDR's page listed several feeds by their old `http://` URLs, which now redirect (some twice) to a `https://` path that itself moved (e.g. `/nachrichten/rheinland/...` → `/nrw/rheinland/...`) — resolved to the final canonical URL for each, since `FeedFetcher` doesn't follow redirects. WDR's Sport feed had no working canonical URL after two redirect hops into a 404 and was dropped.
- **`Feed.build_publisher_index`**: a public broadcaster (tagesschau/SWR/BR/WDR/NDR) now contributes several feeds that must all attribute back to *one* publisher, which the existing "catalog key IS the publisher name" assumption couldn't express. Each `GERMANNEWS_FEEDS` entry can now set `publisher:` to override that (e.g. all 7 "tagesschau – …" feeds set `publisher: "tagesschau"`); entries that don't set it keep today's behavior (the feed name doubles as the publisher name, as for every existing single-feed publisher). `GERMANNEWS_PUBLISHERS`/`AUSTRALIANEWS_PUBLISHERS`/`ISRAELNEWS_PUBLISHERS` are all now built through this one shared class method instead of three near-identical `to_h` blocks. `Feed#publisher_info` dispatches to the right `*_PUBLISHERS` constant by `source` (`const_get("#{source.upcase}_PUBLISHERS")`) instead of hardcoding `GERMANNEWS_PUBLISHERS`, and `MULTI_PUBLISHER_SOURCES` gained `australianews`/`israelnews`.
- `ArticleImageFetcher::ALLOWED_HOSTS` now pulls from a new `Feed.all_catalogued_publisher_domains` (every domain across every multi-publisher catalog, not just germannews) instead of a germannews-only `flat_map`, so AU/IL articles get an `og:image` lead image too.
- Wiring, following the existing precedent exactly: `Feed::SOURCES` gained `australianews`/`israelnews`; two new idempotent seeders (`Feed.seed_australianews_feeds!`/`Feed.seed_israelnews_feeds!`); two new fetchers (`AustraliaNewsFeedFetcher`/`IsraelNewsFeedFetcher`, both with their SSRF allowlist derived from their catalog exactly like `GermanNewsFeedFetcher`); `FeedIngestor::FETCHER_CLASSES` routes both; `Admin::FeedsController::SEED_METHODS` and `/admin/feeds` gained "Seed Australian News Feeds"/"Seed Israel News Feeds" buttons; both wired into `db/seeds.rb`; readme "Feed sources" table updated.
- **No schema change.**
- Verified: all 50 germannews + 15 australianews + 4 israelnews feeds fetched through the real `FeedIngestor.fetcher_for(source).fetch(feed)` path return parsed entries (69/69), each resolving to the correct publisher name (e.g. every "tagesschau – …" and "NDR – …" feed correctly attributes to "tagesschau"/"NDR", not to its own section-qualified feed name). 527 tests green (24 new: `AustraliaNewsFeedFetcherTest`, `IsraelNewsFeedFetcherTest`, plus `Feed`/`FeedIngestor`/`Admin::FeedsController`/`NewsHelper` coverage). `rubocop`/`zeitwerk:check` clean.
- Same operational caveat as the earlier German News catalog, now more so: FOCUS online alone returns ~400 entries and Kölner Stadt-Anzeiger ~1,450 per fetch. Seeded feeds have no `fetch_hour`, so nothing auto-fetches until scheduled — stagger new feeds across the 24 hourly slots rather than fetching everything at once.

### Added — heise and a German-press catalog as two new feed sources (no migrations)

- **`heise` source** (user prompt: "add a new feed for https://www.heise.de/news-extern/news.html" — that URL is heise's *Übersicht unserer Feeds* page, so all 22 feeds listed on it were added, not just one). `Feed::HEISE_FEEDS` covers the newsticker (all news + Top-News), the seven Rubriken (IT, Mobiles, Netzpolitik, Wirtschaft, Wissen, Entertainment, Journal), heise Security + Security Alerts, Developer, Download, tipps+tricks, Autos, and the magazines (c't, c't Fotografie, iX, Mac & i, Make, TechStage, Telepolis). New `HeiseFeedFetcher < FeedFetcher` with `allowed_hosts: %w[www.heise.de www.telepolis.de]` — Telepolis is a heise-medien title on its own host, so it shares the source rather than getting one of its own. Two catalog URLs listed on heise's page are stale 301s and were replaced with their canonical targets, because `FeedFetcher` deliberately does not follow redirects: Make (`/make/rss/hardware-hacks-atom.xml` → `/make/feed.xml`) and TechStage (`techstage.de/rss.xml` → `heise.de/bestenlisten.feed`).
- **`germannews` source** (user prompt: "also use available feeds from https://rss.feedspot.com/german_news_rss_feeds/"). `Feed::GERMANNEWS_FEEDS` holds the 28 usable feeds from Feedspot's "Top 60 German News RSS Feeds": the nationals (tagesschau, ZEIT ONLINE, DER SPIEGEL, Süddeutsche, FAZ, FOCUS, Stern, t-online, taz, deutschland.de, Squirrel News), three political papers (junge Welt, neues deutschland, JUNGE FREIHEIT), and 14 regional papers under a new `local` category. Every one of Feedspot's 57 entries was fetched on 2026-09-20 before being added; the rejects and their reasons are recorded in a comment above the catalog (21 are "Generate RSS" scraper stubs with no feed at all; General-Anzeiger and Rheinische Post return 402; Main-Post 410; German Brief times out; MunichNOW's feed 301s to its homepage; Handelsblatt is only reachable via an internal infrastructure host; The Local Germany emits entry `<link>`s containing newlines; The Munich Eye's `sitemap.rss` is a whole-site sitemap with 4 500+ entries, which one fetch would have turned into thousands of rewrite tasks).
- **`germannews` is the first source with many publishers behind it**, which the public portal's attribution could not express — `NewsHelper::SOURCE_INFO` maps `source` → one publisher, so all 28 papers would have shared one byline and one "read the original on …" domain. Each catalog entry therefore carries a `site:` (the host its *articles* live on, which is often not the feed's host — ZEIT publishes `newsfeed.zeit.de` but links `www.zeit.de`), `Feed::GERMANNEWS_PUBLISHERS` indexes that by feed URL, and `Feed#publisher_info` answers per feed, falling back to the feed's own host for a feed an admin adds by hand. `NewsHelper#source_name/#source_domain/#source_url` now go through a single `publisher_info(feed)` that prefers the feed's own publisher and otherwise keeps the existing `SOURCE_INFO`-by-source behaviour unchanged for bbc/nyt/adhocnews/heise.
- `GermanNewsFeedFetcher::ALLOWED_HOSTS` is **derived from `Feed::GERMANNEWS_FEEDS`** rather than hardcoded, so the SSRF allowlist cannot drift from the feeds actually shipped: a host is reachable exactly because a catalog feed lives there. A test asserts the two stay equal.
- `ArticleImageFetcher::ALLOWED_HOSTS` extended from BBC/NYT to every publisher now ingested (Ad Hoc News, heise + Telepolis, and all 28 German papers, with and without `www.`), so their stories get an `og:image` lead image on the public portal instead of silently rendering image-less. These are *article* hosts, derived from each publisher's `site:`, not the feed hosts. Also fixed a real crash source it exposed: German publishers put umlauts straight in the URL path (junge Welt's `…/böse-banden.html`), which `URI.parse` rejects as non-ASCII — `#article_uri` now percent-escapes and retries instead of logging a warning and reporting no image for every such article.
- New `local` category for the regional papers, registered in `CATEGORY_NAMES_FA` ("اخبار محلی"), `CATEGORY_NAMES_EN` ("Local"), and `CATEGORY_COLORS` so it gets a nav entry and its own accent rather than the fallback red.
- Wiring, following the existing Ad Hoc News precedent exactly: `Feed::SOURCES` gained `heise` + `germannews`; `Feed.seed_heise_feeds!` / `Feed.seed_germannews_feeds!` use the same idempotent `find_or_create_by!`-on-`url` seeder; `FeedIngestor::FETCHER_CLASSES` routes both; `Admin::FeedsController::SEED_METHODS` and `/admin/feeds` gained "Seed heise Feeds" + "Seed German News Feeds" buttons; both seeders wired into `db/seeds.rb`.
- **No schema change** — `source` and `category` were already validated string columns, so nothing here needs a migration.
- Verified: all 50 new feed URLs fetched through the real `FeedIngestor.fetcher_for(source).fetch(feed)` path return parsed entries (50/50), with the correct publisher resolved for each. 503 tests green (20 new: `HeiseFeedFetcherTest`, `GermanNewsFeedFetcherTest`, `NewsHelperTest`, plus `Feed` / `FeedIngestor` / `Admin::FeedsController` coverage). `rubocop` and `zeitwerk:check` clean.
- A caveat worth knowing before enabling everything: these catalogs are much larger per fetch than the BBC/NYT ones. Kölner Stadt-Anzeiger alone returns ~1 450 entries and FOCUS online ~400, so a first fetch of all 28 German feeds enqueues several thousand rewrite tasks. Seeded feeds have no `fetch_hour`, so nothing auto-fetches until a schedule is set — stagger them across the 24 hourly slots rather than pressing "Fetch now" on all of them at once.

### Added — Original article preview on the translation edit page

- `/admin/translations/:id/edit` now shows a "Original source" card above the edit form: the original article's title, description, and (when resolvable) its `og:image` thumbnail, plus a "View original article ↗" link to the source URL on BBC/NYT.
- `Admin::TranslationsController#edit` resolves the thumbnail via the existing `ArticleImageFetcher.call(@translation.article)` (cached, SSRF-guarded — no new fetch logic added).
- Test stubs the article's source URL with WebMock (same pattern already used in `news_controller_test.rb`) and asserts the original title renders. 473 tests green.

### Fixed — Admin feeds index: long feed URLs were clipped instead of readable

- `app/views/admin/feeds/_feed.html.erb`: the URL column used Bootstrap's `text-truncate` (forces `white-space: nowrap` + ellipsis) with only a `title` tooltip to see the full value. Replaced with `word-break: break-all` on the cell's `<small>` so the scheme-stripped URL wraps across multiple lines within the column and is fully visible without hovering; the `max-width: 220px` and title tooltip stay as-is.

### Added — Per-feed Telegram autopost channel (round-the-clock, like the fetch schedule)

- **Migration `20260919010000` — NOT RUN (per project rules). Dev/prod need `bin/rails db:migrate` before `/admin/feeds` will load.** Adds `feeds.autopost_telegram_channel_id` (nullable FK to `telegram_channels`, `nil` = don't autopost this feed — the default). `db/schema.rb` updated by hand + `add_foreign_key`, applied to the test DB with `db:test:prepare`.
- `Feed`: `belongs_to :autopost_telegram_channel` (`optional: true`, `inverse_of:`), an `autoposting` scope, `#autopost_channel_label` (channel name or `"Disabled"`), and `#autoposts?` — true only once the chosen channel is both `enabled` **and** has its own `TelegramChannel#autopost` toggle on. That second gate was a deliberate choice (asked and confirmed): it lets a channel's autoposting be paused without editing every feed pointed at it, at the cost of two settings that must agree — same trade-off the existing `TelegramChannel.autopost` scope already encoded. A bogus `autopost_telegram_channel_id` now fails model validation (`inclusion: { in: ->(_){ TelegramChannel.ids } }`) instead of hitting the raw DB foreign-key constraint, mirroring how `fetch_hour` already handles an out-of-range value.
- `TelegramChannel` gained `has_many :autoposting_feeds, ..., dependent: :nullify` (paired with `Feed`'s `inverse_of:`) — **fixes a real bug the FK addition would otherwise have introduced**: without it, deleting a channel still targeted by a feed would raise `ActiveRecord::InvalidForeignKey` (an unhandled 500) instead of just turning that feed's autoposting off. Regression test added.
- `Autoposter` reworked from channel-fan-out to per-feed routing: `post_translation` now queues to `translation.article.feed.autopost_telegram_channel` only (previously fanned out to *every* `TelegramChannel.autopost`-scoped channel) when `feed.autoposts?`; `run_all`'s queueing phase iterates `Feed.autoposting` and joins `Translation` through `article.feed_id` instead of iterating channels. The delivery phase (pacing, `ready?`, `deliver_pending!`) is unchanged — it already worked per-channel regardless of how a post got queued.
- Admin: `/admin/feeds` Edit/New form gains an "Autopost to" `<select>` (Disabled + every channel); the index gains a sortable "Autopost" column with the same inline-select-and-submit pattern as the fetch-hour Schedule column, via a new `PATCH /admin/feeds/:id/autopost_channel` (mirrors the `schedule` action: blank clears, an unknown id leaves it unchanged, turbo-stream replaces just the row). A feed pointed at a disabled/non-autoposting channel shows a small red "channel not enabled/autoposting" flag inline, so a misconfiguration is visible instead of silently doing nothing. The per-row channel option list (`[name, id]` pairs) is computed once per request (`before_action`) rather than once per row.
- **Fixed while implementing this: `config/initializers/sentry.rb` was activating in the test environment.** The user added a real `sentry_dsn` to Rails credentials since the previous Sentry work landed; because the initializer only checked `SentryConfig.enabled?` (not `Rails.env.test?`), `Sentry.init` started running under `bin/rails test` too, and its background telemetry thread made real HTTP calls that WebMock correctly blocks (`Real HTTP connections are disabled`) — spamming every test run and intermittently hanging/timing out the parallelized suite. Added `next if Rails.env.test?`, matching how `config/environments/test.rb` already forces `ActionMailer`'s `:test` delivery method regardless of `RESEND_API_KEY`, and how both poller initializers (`telegram_autopost_scheduler.rb`/`feed_fetch_scheduler.rb`) already skip test. Sentry now never activates under test, no matter what's in credentials.
- README's periodic-work section explains the per-feed channel + two-gate delivery model.
- 473 tests green (16 new: 7 `Feed` model cases for the new association/validation/scope/label/`autoposts?`; 1 `TelegramChannel` destroy-nullifies regression; 5 `Autoposter` cases reworked/added for per-feed routing incl. multi-feed/multi-channel isolation; 9 `Admin::FeedsController` cases for the form field, inline picker, turbo-stream replace, bogus-id rejection, and the in-row warning flag — note some of these land inside the existing feeds-controller test file alongside the earlier schedule-feature tests, so the file's total grew by more than 9). `rubocop`/`zeitwerk:check`/`brakeman` clean.

### Fixed — `ArticleView`: removed dead geo-IP config, fixed a broken `city`/`country` assignment

- Removed unused leftovers that nothing in the codebase referenced: the `CF_COUNTRY_HEADER`/`CF_FRONT_HEADER`/`GENERIC_COUNTRY_HDR` header-name constants, the `GEO_URL`/`GEO_TIMEOUT` constants, and the `geo_secret` class method — none of these were read by `fetch_country_from_service` (which calls `ipwho.is` directly) or by any other file.
- While in there, fixed a real bug in `fetch_country_from_service`: `city = location_data["city"],\n    country = location_data["country"]` (trailing comma) is a multiple-assignment gotcha — Ruby parsed it as `city = [location_data["city"], location_data["country"]]` with `country` set only as a side effect, so every geolocation lookup cached `city_name` as a two-element array's string form instead of the actual city. Split into two plain assignments.
- No schema/migration changes, no test changes needed (existing 52 tests touching `ArticleView` via `news_controller_test.rb`/`admin/articles_controller_test.rb` still pass). `rubocop` clean.

### Added — Report every rescued exception to Sentry (F-12 from plan2.md)

- Added `sentry-ruby`/`sentry-rails` to the Rails app and `sentry-ruby` to the standalone worker's own `worker/Gemfile`. Both are **inert until a DSN is configured** — nothing is sent anywhere out of the box.
- New `SentryConfig` (credentials-first, ENV fallback — same pattern as `MailerConfig`/`Llmarkt`: `sentry_dsn` credential / `SENTRY_DSN` env) and `config/initializers/sentry.rb`, which only calls `Sentry.init` when `SentryConfig.enabled?`. Deferred to `Rails.application.config.to_prepare` — referencing an autoloaded `app/` constant directly in `config/initializers/*.rb` raises `NameError` at boot (same fix already applied in `config/initializers/action_mailer.rb`/`required_env.rb`). The worker (plain Ruby, no Rails credentials) reads `SENTRY_DSN` from its own environment/`.env` directly.
- **Every `rescue` clause in `app/`, `lib/`, `config/initializers/`, and `worker/worker.rb` now calls `Sentry.capture_exception`** alongside whatever it already did (log, retry, fall back, re-raise) — roughly 40 sites across `ArticleView`/`SearchQuery` (swallowed tracking errors), `Task` (six chain/notify/broadcast rescues), `NewsController`'s 404 handler and priority-bump rescue, every `Api::*` controller, `Publisher`, `LlmarktClient`/`LlmarktSubmitter`, `ArticleImageFetcher`, `FeedFetcher` (including the SSRF-guard `ArgumentError` that re-raises), both in-process poller threads, and the worker's HTTP retry loop, task failure handling, status server, and shutdown path. No rescue was left unreported, including ones that catch an expected/handled condition (a 404, a `RecordNotUnique` race) rather than a bug — deliberate, so nothing needs re-auditing later to decide whether it "counts."
- `Sentry.capture_exception` is a documented no-op when `Sentry.init` was never called, so every one of those ~40 call sites is safe with no DSN configured (verified via `bin/rails runner` and in the worker's own bundle context).
- README gained an "Error Tracking (Sentry)" section; `worker/README.md`'s config table and dependency description gained `SENTRY_DSN`; `.env.example` documents the ENV fallback. Not wired into `config/deploy.yml`/`.kamal/secrets`, matching the existing pattern for other credentials-preferred optional config (`RESEND_API_KEY`, `LLMARKT_*`, `TELEGRAM_ADMIN_*` aren't there either) — set `sentry_dsn` via `bin/rails credentials:edit` for production.
- No schema/migration changes. 11 new tests (`SentryConfig` credentials/ENV precedence; and regression coverage proving the wiring actually fires — `NewsController`'s 404 rescue_from, `SearchQuery.track!`/`.table_exists?`, `BbcFeedFetcher`'s swallowed error and re-raised `ArgumentError`, `Publisher#deliver_pending!`'s Telegram-failure path — each asserts `Sentry.capture_exception` is called with the right exception via `Sentry.stub`). 454 tests green, `rubocop`/`zeitwerk:check`/`brakeman` clean (same 2 pre-existing warnings, nothing new).

### Changed — `/admin/feeds`: schedule is editable inline, URL column no longer dominates the row

- The Schedule column is now an inline `<select>` (Disabled + `00:00`–`23:00`) on every row, so a feed's fetch hour can be set without opening the edit form. Changing it auto-submits to a new `PATCH /admin/feeds/:id/schedule` (`Admin::FeedsController#schedule`) that replaces just that row over Turbo Stream — the same pattern the Enable/Disable toggle already uses. A blank value clears the schedule; an out-of-range hour is rejected by the model validation and the row re-renders unchanged (`@feed.reload`) rather than 500ing.
- The URL column is clipped to 220px with `text-truncate` and the `https://` prefix dropped, so long NYT paths no longer stretch the row. The full URL stays in the DOM (so client-side sorting is unaffected) and is shown via the cell's `title` tooltip.
- Fixed a pre-existing bug in the Enable/Disable turbo-stream path: the replaced row rendered without `telegram_posts_counts_by_feed_id`, so the feed's Posted count/percentage silently fell back to 0 until a full page reload. Both turbo-stream actions now pass the counts through. Covered by a regression test asserting the re-rendered row keeps its "100%".
- No schema/migration changes. 443 tests green (6 new: inline set/clear, turbo-stream row replacement, out-of-range rejection, the index row rendering the selector, and the posted-count regression). `rubocop` clean.

### Added — Per-feed hourly fetch schedule (round-the-clock cron), disabled by default

- **Migration `20260919000001` — NOT RUN (per project rules). Dev/prod need `bin/rails db:migrate` before `/admin/feeds` will load.** Adds two nullable columns to `feeds`: `fetch_hour` (integer, `nil` = not scheduled — the default) and `last_scheduled_fetch_at` (datetime, the once-per-hour claim marker). `db/schema.rb` updated by hand and applied to the test DB with `db:test:prepare`.
- `Feed`: new `FETCH_HOURS` (`0..23`), `validates :fetch_hour, inclusion: { in: FETCH_HOURS }, allow_nil: true`, a `scheduled` scope, and `#fetch_schedule_label` (`"08:00"` / `"Disabled"`). Hours are **server-local** — the sweep compares against `Time.now.hour`, so no timezone conversion happens anywhere (chosen over UTC/Tehran deliberately; see README).
- `FeedIngestor.run_scheduled(now = Time.now)` fetches only the *enabled* feeds whose `fetch_hour` matches the current hour, returning `{ feed_count:, new_count: }`. Each feed is claimed first via a conditional `UPDATE ... WHERE last_scheduled_fetch_at IS NULL OR last_scheduled_fetch_at < <hour start>` (the same claim-then-act pattern `Publisher.deliver_pending!` uses), so a feed is fetched at most once per hour slot however many sweeps race. The claim stamps the sweep's own clock, not `Time.current`, so an injected clock stays self-consistent. The per-feed upsert loop shared with `FeedIngestor.run` was extracted into `ingest_feed`.
- Two things drive the sweep, per the same reasoning as Telegram autopost (external cron isn't confirmed configured on prod, and a cron-only feature would silently never run there): new `bin/rails bbc:fetch_scheduled` rake task for an hourly crontab entry, **and** `config/initializers/feed_fetch_scheduler.rb`, a background thread that polls every 5 minutes under `bin/rails server` only (never console/runner/rake/tests). Running both is safe — that's what the claim guard is for.
- Admin: `/admin/feeds` Edit/New form gains a "Scheduled fetch" `<select>` (Disabled + `00:00`–`23:00`); `fetch_hour` added to the permitted params; the index gains a sortable "Schedule" column showing the slot and how long ago the feed was last auto-fetched (unscheduled feeds sort last). `bbc:fetch` and the admin Fetch buttons are unchanged — they still fetch every enabled feed regardless of schedule.
- 436 tests green (13 new: 6 `FeedIngestor.run_scheduled` cases covering hour matching, disabled feeds, article/task ingest, the once-per-hour claim, the next-hour turnover and the `last_scheduled_fetch_at` stamp; 5 `Feed` validation/label/scope cases; 3 admin controller cases covering the form's 25 options, setting an hour and clearing it). `rubocop`/`zeitwerk:check` clean. `bin/rails bbc:fetch_scheduled` smoke-run against the test DB.

### Added — Sort `/admin/feeds` by posted count and posted percentage independently

- The single "Posted" column (which rendered a raw count plus a "%" badge but only exposed the raw count to the existing client-side `sortable-table` Stimulus controller) is now two columns: "Posted" (count) and "Posted %" (percentage of the feed's articles that have been posted to Telegram). Each has its own `data-sort-value` and its own clickable, independently-sortable header, so a feed can be sorted by either dimension.
- `app/views/admin/feeds/_feed.html.erb`: `posted_percentage` is now computed once as a float (`100.0 * telegram_posts_count / articles_count`, guarded against a zero-article feed) and used both for the sort value and the rounded display badge; `feed.articles.count` is only queried once per row (previously queried twice — once for the Articles column link, once inline in the Posted badge calc).
- No schema/migration/controller changes — purely a view-layer split of an existing derived value; sorting stays entirely client-side. 423 tests green.

### Added — Filter feeds by source, category, and enabled state on `/admin/feeds`

- `Admin::FeedsController#index` (and `#fetch`, which re-renders the same index) now accept `enabled`, `source`, and `category` query params. `enabled` defaults to `"enabled"` when absent, so the page shows only enabled feeds by default; `"disabled"` and `"all"` are the other two states. `source`/`category` filter to an exact match when present.
- `app/views/admin/feeds/index.html.erb` gained a filter bar: Status toggle buttons (Enabled/Disabled/All, with counts) mirroring the app's existing toggle-filter style, a Source button group (reusing the shared `admin/shared/filter_group` partial, only rendered when more than one source exists), and a Category `<select>` dropdown (auto-submitting, since the feed catalog spans ~25 categories) — all preserve each other via query params.
- The "Enable"/"Disable" turbo-stream toggle button now forwards the active filter query params, and `Admin::FeedsController#toggle` checks whether the just-toggled feed still matches that filter (`feed_matches_filter?`) — if not (e.g. disabling a feed while viewing "Enabled" only), the turbo-stream response removes the row instead of leaving a stale one in place.
- No schema/migration changes. Added 6 controller tests (default enabled-only listing, `enabled=all`, `enabled=disabled`, source filter, category filter, turbo-stream row removal on filtered-out toggle); updated the existing turbo-stream toggle test to pass `enabled=all` since it asserts the row is replaced, not removed. 423 tests green, `rubocop` clean.

### Fixed — Telegram posts triggered via the Telegram admin bot (and the web admin "Post" button) were still sent instantly, bypassing the posting schedule

- Root cause: the earlier `Autoposter` throttle (25-40 min between posts, see the entry below) only gated the `TelegramChannel.autopost` sweep/chain path — but the only configured channel in this app has `autopost: false`, so **every real Telegram post has always gone out through a human explicitly tapping "publish"**, either the Telegram admin bot's one-tap inline button (`TelegramAdminNotifier#post_to_channel`) or the web admin's "📤 Post" button (`Admin::TranslationsController#post_to_channel`) — both called `Publisher.post_to_channel`, which sent to Telegram synchronously and instantly. The previous fix never touched that path, so approving a backlog of stories in quick succession (tapping "publish" repeatedly in Telegram) still dumped them all onto the channel within seconds.
- Fix: split `Publisher.post_to_channel` (used by all three trigger paths — autopost, the web button, and the bot tap) into two steps. It now only **claims/queues** the translation+channel pair as a `pending` `TelegramPost` row and returns immediately — no Telegram call, no `article.status = "posted"` yet. A new `Publisher.deliver_pending!(channel)` does the actual Telegram API call for the oldest queued post on a channel, and only `Autoposter.run_all` calls it, gated by the existing `Autoposter.ready?` throttle — so it doesn't matter *how* a post got queued, delivery to a given channel is always paced ~25-40 min apart. `Autoposter.run_all`'s sweep now also covers every *enabled* channel (not just autopost ones) for the delivery step, since a human-approved post can be queued on any of them.
- Because delivery is no longer synchronous, *something* has to keep calling `Autoposter.run_all`. Rather than assume the documented `bbc:autopost` cron entry is actually configured on the production server (confirmed with the user: it isn't, or they're not sure) — which would have silently stopped all Telegram posting outright — added a self-contained in-process poller: `config/initializers/telegram_autopost_scheduler.rb` starts a background thread that calls `Autoposter.run_all` every minute, only under `bin/rails server` (never console/runner/rake/tests). No new gem, no migration, consistent with "no in-app job queue for LLM work" (this isn't LLM work). Safe to run alongside an external cron too, if one is ever added: `Publisher.deliver_pending!` now claims a post with a conditional `UPDATE ... WHERE status = 'pending'` (new transient `"sending"` status on `TelegramPost`) before sending, so two concurrent sweeps can't double-deliver the same post.
- UI now distinguishes "queued, not yet sent" from "posted": the web admin's per-channel Post buttons (translation show + article show pages) and the Telegram bot's inline buttons show "⏳ queued/در صف" instead of silently doing nothing on a second tap while a post waits its turn, and "✓ / ✅ ارسال شد" only once actually delivered.
- No schema/migration changes (`TelegramPost.status` was already a plain string column; `"sending"` is just a new allowed value). 417 tests green (12 new: `test/services/publisher_test.rb`, `test/services/autoposter_test.rb`; 1 existing `TelegramAdminNotifierTest` case updated for the new queued-not-instant behavior). `rubocop`/`zeitwerk:check` clean. Verified live: booted a throwaway dev server, confirmed the new scheduler thread starts and runs its poll loop without error against the real dev DB (a no-op there since the one real channel has no autopost/pending backlog, so nothing was actually sent to the live channel during verification).

### Changed — Admin Analytics "Top articles" table now splits views by FA/EN edition

- The summary cards at the top of `/admin/analytics` already broke total views down by edition (Persian/English), but the "Top articles" table below it showed one combined "Views" count per article with no indication of which edition those views came from — since every article is viewable in both editions, that count was ambiguous.
- `Admin::AnalyticsController#show`: `@top_articles` now groups `ArticleView` by `article_id` *and* `edition` (was: `article_id` only) and reshapes into `{ article_id:, title:, fa_count:, en_count:, count: }` rows, still sorted by total views descending and capped at 15.
- `app/views/admin/analytics/show.html.erb`: the table gained separate "FA views" / "EN views" columns alongside the existing bold "Total" column (was a single "Views" column).
- No schema/migration changes. Verified with a throwaway controller test against real FA/EN-tagged `ArticleView` rows (asserted the two count columns render the correct split), then deleted the test — logic also spot-checked against the live dev DB's 22 existing `ArticleView` rows via `bin/rails runner`. 405/405 existing tests still green, `rubocop` clean.

### Changed — Autoposting to Telegram is now throttled to ~25-40 minutes between posts per channel

- Root cause: `Autoposter.post_translation` fires immediately after every translate task completes (task chaining), and the `bbc:autopost` cron sweep (`Autoposter.run_all`, every 5 min per `lib/tasks/bbc.rake`) posted *every* unposted translation for a channel in one pass. Neither path paced deliveries, so a burst of translations finishing close together (e.g. a feed fetch that enqueues many rewrites at once) all landed on the Telegram channel within seconds of each other — reads as automated spam rather than a real channel.
- Fix: `app/services/autoposter.rb` gained `Autoposter.ready?(channel)`, which checks the `posted_at` of the channel's most recent `TelegramPost` and requires `MIN_INTERVAL` (25 min) plus a random `JITTER` (0-15 min) to have elapsed before allowing another post — so gaps land somewhere in the ~25-40 min range instead of a fixed cadence. Both `post_translation` and `run_all` now skip a channel that isn't ready yet; `run_all` also posts at most one translation per channel per sweep (was: all of them) so the cron tick can't burn through the whole backlog in one go. Anything skipped for being too soon is simply left unposted and picked up by a later cron tick once the channel is ready again — no new queue/table needed, `posted_at` (already on `telegram_posts`) is the only state used.
- Scope: only the automated paths (task-chain autopost, `bbc:autopost` cron) are throttled. `Admin::TranslationsController#post_to_channel` (the manual "post now" button) still calls `Publisher.post_to_channel` directly and is unaffected — an editor's explicit action should never be rate-limited.
- No schema/migration changes. 41/41 `test/models/task_test.rb` + `test/models/telegram_channel_test.rb` still green.

### Fixed — `Admin::UsersControllerTest#test_update_changes_role_and_name_without_touching_the_password` (and every other test hitting `log_in_as`) raised `ArgumentError: unknown keyword: quirks_mode`

- Root cause: `Gemfile.lock` had drifted to `json (3.0.2)` (pulled in transitively, unpinned in the `Gemfile`) without anyone touching the `Gemfile`. `ActiveSupport::JSON.encode`/`.decode` (`activesupport-8.0.5.1`) still call `::JSON.generate`/`::JSON.parse` with a `quirks_mode:` keyword, which the `json` gem removed in 3.x. Rails' default cookie serializer is `:json`, so anything that writes to the session cookie — including `log_in_as`'s `post admin_login_path` — round-trips through `ActiveSupport::JSON` and blew up on every controller test that logs in.
- Fix: pinned `gem "json", "< 3"` in `Gemfile`, then `bundle lock --update json` (only the `json` entry changed in the lock file, back to `2.21.2`; left the rest of the pre-existing `Gemfile.lock` diff — Rails 8.0.5 → 8.0.5.1 and other patch bumps — untouched since those weren't the cause and weren't reverted). Full suite green: 405 runs, 0 failures/errors.

### Fixed — `app/assets/stylesheets/application.css` now actually loads on admin pages

- `app/views/layouts/admin.html.erb` never included `application.css` — only the public `application.html.erb` layout did (via `stylesheet_link_tag :app`), so every rule ever added to that file (including the pre-existing `.table>:not(caption)>*>* { padding: .0rem !important; }`) was silently dead on `/admin/*`. Added `<%= stylesheet_link_tag :app, "data-turbo-track": "reload" %>` to the admin layout's `<head>`, matching the public layout. Verified live: `td` `padding-top` was `16px` (Bootstrap default) before the fix and `0px` after, confirmed via a throwaway admin user + Playwright (deleted afterward). 134/134 `test/controllers/admin/*` still green.
- This also means the sort-indicator CSS added earlier in this file for the Feeds JS-sortable-table work (below) could move out of the admin layout's inline `<style>` block and into `application.css` proper now that it's loaded — left as-is for this pass since it already works; worth consolidating next time that file is touched.

### Changed — Admin Feeds index sorts client-side (all columns), no page reload

- Feeds isn't paginated (unlike Articles/Translations/etc.), so every column can be sorted in the browser instead of round-tripping to the server. New `app/javascript/controllers/sortable_table_controller.js` (Stimulus) sorts `<tbody>` rows in place on header click, toggling asc/desc and inferring type (`data-sort-type="number"` for numeric columns, plain string compare otherwise); cells that render formatted content (the Articles link, the Posted count+percentage badge, the Enable/Disable button) carry a `data-sort-value` attribute so sorting isn't fooled by markup.
- `app/views/admin/feeds/index.html.erb` header cells switched from the request-based `sort_link` helper (still used as-is by the paginated admin pages) to plain `data-action="click->sortable-table#sort"` headers — now every column is sortable (previously only Name/Category/Source/Status were, via `sort_link`), including URL, Articles, and Posted.
- `Admin::FeedsController` dropped its now-unused `SORT_COLUMNS`/`sorted_feeds`/`params[:sort]` handling (`index`/`fetch` just do `Feed.order(:name)`) since sorting no longer touches the server.
- The ▲/▼ sort indicator CSS went into `app/views/layouts/admin.html.erb`'s existing inline `<style>` block, not `app/assets/stylesheets/application.css` — turns out the admin layout never loads that asset-pipeline file at all (only Bootstrap via CDN + its own inline `<style>`), so a first pass at this landed in a stylesheet that's dead weight for every admin page. Caught it because the indicator silently didn't render in a live check; moved the rule to where admin CSS actually lives.
- Also fixed a bug in the "Posted to Telegram" percentage (introduced when that column was reshaped to show a % badge): it fell back to `feed.articles.count` instead of `0` for feeds with zero Telegram posts, which rendered as a false 100%.
- Verified live: started the dev server against a throwaway admin user (not a real account), used Playwright to click each header and confirm rows actually reorder (text columns alphabetically, numeric columns — Articles/Posted — by the underlying count via `data-sort-value`, both directions) *and* that the ▲/▼ indicator actually renders (`getComputedStyle` on the `::after` pseudo-element, plus a screenshot). Dev server stopped and the throwaway user deleted afterward. 8/8 `Admin::FeedsControllerTest` still green.

### Added — Admin Feeds index shows a "Posted to Telegram" count per feed

- New "Posted to Telegram" column in `app/views/admin/feeds/_feed.html.erb`, next to the existing Articles count, showing how many `TelegramPost`s with `status: "posted"` trace back to each feed (via `article -> translations -> telegram_posts`).
- `Admin::FeedsController#index`/`#fetch` compute all feeds' counts in one grouped query (`telegram_posts_counts_by_feed_id`, `TelegramPost.posted.joins(translation: :article).group("articles.feed_id").count`) passed as a local to the partial, avoiding an N+1 per row. `_feed.html.erb` falls back to a lazy per-feed query when the local isn't supplied (used by the single-row Turbo Stream render in `toggle.turbo_stream.erb`).
- No schema changes. No migrations. 8/8 existing `Admin::FeedsControllerTest` tests green.

### Fixed — Admin Turbo was never actually loaded; feed toggle now updates via Turbo Stream, no full page navigation

- Root cause found while wiring up an AJAX feed enable/disable toggle: `app/views/layouts/admin.html.erb` never called `javascript_importmap_tags`, so **Turbo was not loaded anywhere in the admin section at all** — every `data-turbo-confirm` (e.g. the Delete buttons on Feeds/Articles/etc.) was silently doing nothing (forms submitted immediately with no confirmation dialog), the layout's own `turbo:submit-start`/`turbo:submit-end` spinner JS and `turbo:load` bulk-select init never fired, and the existing `admin/tasks/retry.turbo_stream.erb` view was dead code (every request fell through to the `format.html` redirect branch since the browser never sent a `text/vnd.turbo-stream.html` Accept header). Added `<%= javascript_importmap_tags %>` to the admin layout `<head>` (matching the public `application.html.erb` layout) — confirmed via a live Playwright smoke test that `data-turbo-confirm` now shows its dialog and Turbo Stream responses now patch in place with zero extra network requests.
- `Admin::FeedsController#toggle` now responds with a Turbo Stream (new `app/views/admin/feeds/toggle.turbo_stream.erb`) that swaps just the toggled row via `turbo_stream.replace dom_id(@feed)`, falling back to the existing full-page redirect for non-Turbo requests (same `respond_to` pattern already used by `Admin::TasksController#retry`). The feeds `<tr>` markup was extracted into `app/views/admin/feeds/_feed.html.erb` (rendered as `<%= render @feeds %>` from the index) so the same partial backs both the initial table render and the stream update. Feed sorting (`sort_link` on Name/Category/Source/Status) was already implemented from an earlier session — verified still working, unaffected by this change.
- Verified live end-to-end with a disposable admin user + feed in a throwaway copy of the test DB (not dev/prod): clicking Enable/Disable now fires exactly one `POST .../toggle` request returning `text/vnd.turbo-stream.html`, with no follow-up page GET or CSS/JS re-fetch — before the fix, the same click produced a 302 redirect followed by a full page reload (re-fetching Bootstrap/icons from the CDN every time). 405 tests green (2 new: turbo-stream toggle response test). `rubocop`/`zeitwerk:check` clean.

### Added — Ad Hoc News (ad-hoc-news.de) feeds as a third feed source (no migrations)

- New `Feed::SOURCES` entry `"adhocnews"` alongside `bbc`/`nyt`; `Feed::ADHOCNEWS_FEEDS` is the German-language catalog of all 12 feeds listed at https://www.ad-hoc-news.de/rss (All News, Ad Hoc Notices, Stock Market, Economy, Politics, Sports, Entertainment, Science, Company News, Police Reports, International, Corporate News), mapped onto the existing canonical categories where a good fit exists (`business`, `politics`, `sports`, `arts`, `science`, `world`) plus one new `"police"` category (same precedent as NYT's extra topical sections that also aren't in the nav menu). `Feed.seed_adhocnews_feeds!` follows the same idempotent `find_or_create_by!`-on-`url` pattern as the BBC/NYT seeders; wired into `db/seeds.rb`.
- New `AdhocnewsFeedFetcher < FeedFetcher` (`allowed_hosts: %w[www.ad-hoc-news.de]`) — the site serves Atom (not RSS 2.0), which Feedjira already auto-detects and parses through the same `title`/`url`/`summary`/`published` interface, so no base-class changes were needed. `FeedIngestor::FETCHER_CLASSES` routes `"adhocnews"` feeds to it.
- `Admin::FeedsController#seed` refactored from an if/else into a `SEED_METHODS` lookup (`bbc`/`nyt`/`adhocnews` → seeder method + label) so adding a 4th source later is a one-line change; `/admin/feeds` gained a "Seed Ad Hoc News Feeds" button. `NewsHelper::SOURCE_INFO` gained an `"adhocnews"` entry (name/domain/url) so the public portal's "Read the original on ad-hoc-news.de" link and structured data work for these articles.
- All 12 feed URLs verified live (200 OK, real Atom content) before adding. No schema/migration changes — `source` was already a validated string column. 404 tests green (10 new: `AdhocnewsFeedFetcherTest`, `Feed`/`FeedIngestor`/`Admin::FeedsController` coverage). `rubocop`/`zeitwerk:check` clean.

### Fixed — Phase 1 pipeline reliability from plan2.md (C-4, H-5, H-8, H-9, H-3, H-12, H-11, M-4)

- **C-4** (duplicate task execution race) — `Task::LLMARKT_JOB_TIMEOUT` (20 min) is now the single source of truth for the llmarkt job timeout (`LlmarktSubmitter#submit_request` reads it instead of a hardcoded `20.minutes`), and `Task::STALE_AFTER` is derived from it plus a 10-minute buffer (was a flat 15 minutes, *below* the llmarkt timeout — a legitimately-running llmarkt job could get reclaimed and executed a second time by the Ollama worker). `Task#requeue!` now clears `external_job_id` so a reclaimed task's stale job can't be mistaken for the new attempt (priority/retry mirroring, webhook routing). `LlmarktSubmitter.handle_callback`/new `.handle_failure` run inside `task.with_lock` and ignore any webhook whose `job_id` doesn't match the task's current `external_job_id` (`Api::LlmCallbacksController` now passes `params[:job_id]` through). `Task#complete!`/`#fail!` are idempotent (`return if completed?`) so a late/duplicate callback can never re-run the chain or clobber a completed result.
- **H-5** (non-atomic `complete!`) — `Task#complete!` now writes the target/article/task status inside one `transaction`, and only *after* that commits does it run the chain (`chain_translate!`/`chain_refine!`/`chain_autopost!`/`notify_admin_bot!`) — each individually rescued, matching the pattern `chain_autopost!` already used. A chain failure can no longer flip an already-completed target to `error` via `Api::TasksController#complete`'s rescue, since any exception before the transaction commits now rolls back cleanly instead of leaving a completed target with a task the controller thinks needs `fail!`.
- **H-8** (Telegram Markdown breakage) — `TelegramPoster` and `TelegramAdminNotifier` switched from `parse_mode: "Markdown"` (rejects the whole message on any unbalanced `*`/`_`/`[`/backtick — routine in LLM-generated Persian text) to `parse_mode: "HTML"` with every interpolated value passed through `CGI.escapeHTML`. New test coverage for hostile titles containing `<script>`/`&`/`"`.
- **H-9** (translator not stripping `<think>`) — new shared `LlmText.clean` (strip `<think>…</think>`, `strip`) replaces three near-identical copies of the same regex in `ArticleRewriter`/`TranslationRefiner`; `ArticleTranslator.process` — which never stripped reasoning blocks at all — now uses it too, so a reasoning model (qwen3 family) configured for translation can no longer leak chain-of-thought onto the portal/Telegram.
- **H-3** (no feed-fetch timeout) — `FeedFetcher#entries` now passes `timeout: 10` to `HTTParty.get` (previously no timeout at all, so one slow RSS host could hang the fetch indefinitely).
- **H-12** (task-claim lock contention) — `Task.claim_next!` now locks with `"FOR UPDATE SKIP LOCKED"` (PostgreSQL; a no-op on SQLite, which serializes writers at the connection level anyway) so concurrent worker polls claim different rows instead of queueing behind the head-of-queue lock; `reclaim_stale!` moved outside the claim transaction (it's idempotent and was needlessly lengthening the lock hold).
- **H-11** (`async` Action Cable adapter in production) — added the `solid_cable` gem; production now uses `adapter: solid_cable` in `config/cable.yml`, folded into the primary database (no `connects_to`/separate `cable` db — same pattern as Solid Cache) via a new `solid_cable_messages` table. The previous `async` adapter only delivered broadcasts within the same process (silently dropping anything broadcast from a rake task/console) and would break outright with more than one web process.
- **M-4** (duplicate Telegram posts) — new `Publisher` service (`app/services/publisher.rb`) consolidates the three near-identical create-post/send/update sequences previously duplicated in `Autoposter`, `Admin::TranslationsController#post_to_channel`, and `TelegramAdminNotifier#post_to_channel`; a new unique index on `telegram_posts(translation_id, telegram_channel_id)` (+ matching `TelegramPost` model validation) backs its claim-then-post pattern so the autopost sweep, the task chain, and the admin bot can't race into duplicate posts to the same channel.
- Migrations added for the record (per project rule, **not run** against dev/prod — `db/schema.rb` updated manually and `db:test:prepare` run so tests pass): `20260716000001_add_unique_index_to_telegram_posts.rb`, `20260716000002_create_solid_cable_messages.rb`. **NOTE: dev/prod DBs need `bin/rails db:migrate` before Solid Cable or the new unique index take effect** — if any production `telegram_posts` rows already have duplicate `(translation_id, telegram_channel_id)` pairs, that migration will need those deduped first.
- 395 tests green (2 telegram_poster_test.rb/telegram_admin_notifier_test.rb updated for the HTML parse-mode switch, 1 new HTML-escaping test added, 1 stale tautological test removed that asserted against a hand-built string instead of real service output). `rubocop`/`zeitwerk:check` clean. Brakeman unchanged (still the 1 known M-9 warning). Verified live via `bin/rails runner`: `complete!` transactionality/idempotency/think-stripping and `requeue!` clearing `external_job_id`, plus Solid Cable's `config/cable.yml` resolving correctly.
- **Not done in this pass** (remaining Phase 1 exit-criteria item, and everything in Phases 2–4 — tracked in [plan2.md](plan2.md)): no chaos test was run (kill the worker mid-task, let llmarkt time out, replay duplicate webhooks) — the fixes above were verified individually (unit tests + a scripted `bin/rails runner` smoke check), not under an actual induced race.

### Fixed — Phase 0 security hardening from plan2.md (C-1, C-2, C-3, C-5, C-6, H-13)

- **C-1** — `current_user` (`ApplicationController`) now looks up `User.active.find_by(id: session[:user_id])` instead of ignoring `active`, so deactivating a user at `/admin/users` immediately ends any session they already hold instead of only blocking future logins. `Admin::SessionsController#logged_in?` gets the matching `User.active.exists?` check. New regression test: "disabled user with a live session is redirected to login".
- **C-2** — `Admin::SessionsController#create` now calls `reset_session` before setting `session[:user_id]` (prevents session fixation — a session id planted before authentication no longer survives login); `#destroy` calls `reset_session` instead of `session.delete(:user_id)`.
- **C-3** — Added Rails 8 `rate_limit` to the two unauthenticated write endpoints attackers can hammer: `Admin::SessionsController#create` (10 attempts / 3 minutes, re-renders the login form with a friendly alert) and `Admin::PasswordResetsController#create` (5 / 15 minutes, redirects to login) — stops unlimited password guessing and reset-email mail-bombing/Resend-quota burn.
- **C-5** — Removed `protect_from_forgery with: :null_session` from `Admin::TranslationsController` **and** `Admin::RewritesController` (the plan only named the first, but both had the same leftover override) — a forged request without a CSRF token is now rejected outright instead of proceeding with a nulled session. Both controllers now inherit the app's default `:exception` forgery protection.
- **C-6** — `config.hosts` was fully commented out in production, so any `Host:` header was accepted (cache/SEO-poisoning risk via `request.base_url`-built URLs). Now derived from the existing `app_base_url` credential/`APP_BASE_URL` env var (already used by `Llmarkt`/mailer for webhook URLs — no new config introduced) via `URI.parse(app_base_url).host`. Also un-commented `config.host_authorization` to exclude `/up` from the check.
- **H-13** — `allow_browser versions: :modern` moved from `ApplicationController` to `Admin::BaseController`, so the public news portal (older Android WebView/Chrome traffic) no longer gets a bare 406 — only the admin area requires a modern browser.
- 395 tests green (394 + 1 new). `rubocop`/`zeitwerk:check` clean. Brakeman: same 1 known medium warning (M-9, unrelated — tracked separately). No migrations, no schema changes.
- **Not done yet** (remaining Phase 0/1+ items tracked in [plan2.md](plan2.md)): C-4 (llmarkt/stale-reclaim duplicate-execution race), H-5 (non-atomic `complete!`), H-8 (Telegram Markdown escaping), and everything in Phases 1–4.

### Added — plan2.md: comprehensive code review & strategic improvement plan (documentation only, no code changes)

- Full-codebase architect review written to [plan2.md](plan2.md): every file under `app/` plus `db/schema.rb`, routes, initializers, deploy/env config, and the standalone `worker/worker.rb` were read; the test suite (394 runs, 0 failures) and Brakeman (1 medium warning) were run as validation inputs. No code, schema, or configuration was modified.
- The plan catalogs **6 Critical**, **13 High**, **15 Medium**, and 10 low-priority findings with file/line references — headline items: deactivated users keep working sessions (`current_user` never checks `active`), no `reset_session` on login (session fixation), a duplicate-task-execution race between the 15-minute stale-task reclaimer and 20-minute llmarkt jobs, `protect_from_forgery with: :null_session` left on `Admin::TranslationsController`, disabled production host authorization, synchronous third-party geolocation/og:image HTTP calls in the public request path, missing DB indexes, and Telegram Markdown-escaping failures.
- Also includes: refactor proposals (task orchestrator, StoryPool query object, single Telegram `Publisher`, shared LLM-text cleaner), an architecture assessment (cache-as-database anti-pattern, need for an in-app background executor for non-LLM I/O), 15 prioritized feature proposals with effort estimates (portal RSS feeds, pipeline health alerting, persisted tags + tag pages, full-text search, LLM quality review, …), a metrics/validation protocol, and a 5-phase roadmap.

### Changed — Telegram admin bot: skip the channel picker (but keep a one-tap confirm) when only one channel is enabled

- The admin bot's "📤 انتشار در کانال تلگرام" (publish to a Telegram channel) button always opened a channel-picker submenu — pointless friction when the site has just one channel to post to. `TelegramAdminNotifier#publish_button` now, with **exactly one** enabled `TelegramChannel`, renders a direct one-tap post button ("📤 انتشار در <channel name>", callback `post:<id>:<channel_id>`) instead of the submenu button. It does **not** auto-publish — the admin still taps once to send, preserving the human review gate before anything hits the channel; a re-sent notification for an already-posted story shows "✅ ارسال شد به <channel name>" and re-posts if tapped. With **zero or several** enabled channels, behavior is unchanged: the button opens the picker submenu (`channels:<id>`).
- (Supersedes an earlier auto-publish-on-notify approach from this session, which the user reversed — publishing should not happen without an explicit tap.)
- 394 tests green (`telegram_admin_notifier_test.rb`: one enabled channel → direct one-tap button, nothing posted on notify; several enabled channels → submenu, nothing posted on notify). `zeitwerk:check` clean. No migrations.

### Fixed — worker task-completion API no longer blanket-permits response params

- `Api::TasksController#responses_param` used `params.require(:responses).permit!`, which allows any key through mass assignment (flagged by Brakeman as a `MassAssignment` risk). Every `*.requests` builder (`ArticleRewriter`, `ArticleTranslator`, `TranslationRefiner`, `FeaturedSelector`, `TagGenerator`) only ever reads `responses["title"]`, `["body"]`, `["featured"]`, or `["tags"]`, so swapped in an explicit `RESPONSE_KEYS` allow-list (`app/controllers/api/tasks_controller.rb`) instead. Reviewed the paired Brakeman finding on `Admin::UsersController#user_params` permitting `:role`/`:active` — that's the intended admin-only user-management function (the controller has `before_action :require_admin!`), so left as-is.

### Added — "Needs Edit" sidebar menu: manual-edit queue in one place, with a live count badge

- Manual-edit-flagged translations were only reachable by opening `/admin/translations` and manually toggling the "Needs edit" filter — nothing surfaced them proactively. Added a dedicated **"Needs Edit"** item to the admin sidebar ([layouts/admin.html.erb](app/views/layouts/admin.html.erb), right under "Translations") that links straight to the pre-filtered queue (`admin_translations_path(needs_manual_edit: "1")`), reusing the existing filter/sort/pagination and the per-row "Needs edit" badge rather than duplicating a list view.
- The menu item carries a **live count badge** (yellow, hidden when zero) of how many translations are currently flagged, via a new memoized `ApplicationHelper#manual_edit_review_count` (`Translation.needs_manual_edit.count`, at most one COUNT per page load). Refined the "Translations" vs. "Needs Edit" active-state so exactly one highlights (keyed on `params[:needs_manual_edit]`).
- Visible to **both editors and admins** (placed outside the admin-only nav block), since the manual-edit workflow is primarily the editors' — consistent with Translations/Articles being available to both roles.
- 391 tests green (5 new in `Admin::TranslationsControllerTest`: the `needs_manual_edit` filter, the menu link, and the badge count showing/hiding). `rubocop`/`zeitwerk:check` clean. No migrations.

### Added — cute in-app "story not found" page for bad/unpublished news links

- A bad slug and an archived (unpublished) translation both raised an unhandled `ActiveRecord::RecordNotFound`, which Rails answered with the generic static `public/404.html` — no site chrome, no bilingual copy, not even the right font. `NewsController` now has `rescue_from ActiveRecord::RecordNotFound, with: :render_story_not_found`, rendering a new `news/not_found` view (HTTP 404) inside the normal `news` layout — nav, "Latest News"/categories sidebar, and footer all still render, since `load_chrome` has already populated them by the time any action's lookup fails. "Not found" and "unpublished" are the same case by construction: `published_translations`/`Article.not_archived` already exclude archived rows from the lookup scope.
- The page itself: a newspaper icon with a dizzy-face badge (Bootstrap Icons, no new assets), a friendly bilingual headline/body (new `not_found_*` keys in `NewsHelper::UI_STRINGS`), and two buttons — back to the homepage, or to search. Tagged `noindex, follow` (new `content_for(:robots)` override point in `layouts/news.html.erb`, previously hardcoded) so error pages don't get indexed.
- 387 tests green (3 new: unknown slug, archived translation, English edition — all assert `:not_found` status and the rendered copy).

### Changed — Telegram admin bot: notify only after refine, add source/portal link buttons

- `Task#complete!` used to call `TelegramAdminNotifier.notify` for both the `"translate"` and `"refine"` kinds — an editor got DMed on the raw machine translation *and again* after the smart-edit refine pass. Removed the notify call from the `"translate"` case; the admin bot now only fires once `TranslationRefiner` has produced the refined version (or never, if a translation's refine step is skipped/fails), so editors see one message per story instead of two.
- `TelegramAdminNotifier#main_menu` gains three read-only link buttons (plain Telegram `url` buttons, no callback round-trip): the source article (`translation.article.url`), the story's English portal page (`/en/news/:slug`), and its Persian portal page (`/news/:slug`), built from `Llmarkt.app_base_url` (the same "public URL of this app" config already used for webhook URLs/mailer). The two portal buttons are skipped entirely when `app_base_url` isn't configured (a relative URL would be rejected by Telegram); the source-article button always shows since `Article#url` is required.
- 384 tests green (task_test.rb updated to assert `"translate"` no longer notifies and moved the notify-failure-is-swallowed test onto a `"refine"` task; telegram_admin_notifier_test.rb has new coverage for the link buttons, with/without `app_base_url`). `rubocop`/`zeitwerk:check` clean.

### Added — expanded news portal categories to cover NYT topical sections

- `NewsHelper::CATEGORY_NAMES_FA`/`CATEGORY_NAMES_EN`/`CATEGORY_COLORS` only had the 7 BBC categories; every NYT feed category outside that set (`Feed::NYT_FEEDS`) fell back to its raw English slug (e.g. "sports", "arts") in nav, homepage sections, and the sidebar category list, with no accent color.
- Added 9 curated NYT topical categories with proper FA/EN names and accent colors: `us`, `politics`, `sports`, `arts`, `style`, `travel`, `education`, `climate`, `opinion`. Deliberately excluded the classifieds-like/meta NYT feed categories (`jobs`, `realestate`, `autos`, `obituaries`, `nyregion`, `wire`, `trending`) — their articles still ingest and display, just without a dedicated nav/section entry for now.
- Nav, homepage magazine sections, and the sidebar category list all derive from `CATEGORY_NAMES_FA`'s key order, so no other code changed — they picked up the 9 new categories automatically. `llms.txt`'s category list is now generated from `CATEGORY_NAMES_EN` instead of a hardcoded string.

### Fixed — article page hardcoded "BBC News"/`bbc.com` regardless of the story's actual feed source

- `NewsHelper::UI_STRINGS[:read_source]` and the article `show.html.erb` structured data (`meta[name=author]` and the JSON-LD `author`) always said "BBC News" / linked `bbc.com`, even for NYT-sourced stories (`Feed#source == "nyt"`).
- Added `NewsHelper::SOURCE_INFO` (name/domain/url per `Feed#source`, `bbc` and `nyt`) plus `source_name`/`source_domain`/`source_url`/`read_source_label` helpers. `read_source` UI strings are now `%{domain}`-templated and filled in from the article's own feed, so the "read the original" link and the article's structured metadata correctly reflect BBC vs. NYT per story.

### Fixed — `ArticleImageFetcher` never fetched images for NYT articles

- `ArticleImageFetcher::ALLOWED_HOSTS` (the SSRF allow-list gating which article source URLs may be fetched for their `og:image`) only listed BBC hosts, even though the app has ingested NYT articles (`www.nytimes.com`) since `NytFeedFetcher`/`Feed::NYT_FEEDS` were added. Every NYT article's `fetch_og_image` call hit the host-allow-list guard and returned `nil` before ever attempting the HTTP fetch, and that miss was then cached as `""` for a full week (`CACHE_TTL`), so NYT stories never showed a hero image.
- Added `www.nytimes.com`/`nytimes.com` to `ALLOWED_HOSTS`. Existing NYT articles that already have a cached empty-string miss will keep showing no image until their week-long cache entry expires — clear the `article_og_image/<id>` cache keys (or wait it out) to see images immediately.

### Added — Prompts moved to the database, with versioning and revert (migration `20260705000003`)

- **New `Prompt`/`PromptVersion`/`PromptVersionUsage` models** replace the hardcoded prompt-text constants that used to live in `ArticleRewriter`, `ArticleTranslator` (which read the root `prompt` file), `TranslationRefiner`, `TagGenerator`, and `FeaturedSelector`. `Prompt` is a named slot (`rewrite_body`, `rewrite_title`, `translate`, `refine_title`, `refine_body`, `tag`, `feature`); its actual text lives on immutable `PromptVersion` rows (`number`, `content`, `user`, `change_note`) so every edit is kept as history. `Prompt#current_prompt_version` is what a fresh request is always built from (`Prompt.current_version(key)` / `Prompt.content_for(key)`) — editing a prompt never overwrites content in place, it creates a new version and repoints `current_prompt_version` at it (`Prompt#add_version!`); reverting (`Prompt#revert_to!`) creates a **new** version copying an older one's content rather than rewinding, so history stays a simple append-only timeline. `Prompt.seed_defaults!` (called from `db/seeds.rb` and from `test_helper.rb`'s global `setup`) seeds the 7 slots with their original wording as v1, and is idempotent — safe to call repeatedly without touching a prompt an admin/editor has already edited.
- **Admin/editor prompt editing, not admin-only**: new `/admin/prompts` (`Admin::PromptsController`, index/show/edit/update + `revert`) — deliberately not gated behind `require_admin!`, since editors are expected to tune prompt wording as part of the editorial workflow. The show page lists full version history (who wrote each version, when, a `change_note`, and an expandable "view this version's text" panel) with a "Revert to this version" button on every non-current version. New sidebar link.
- **Task ↔ prompt version traceability**: every request built by the five services now embeds a `prompt_version_id` alongside its existing `key`; `Task#record_prompt_version_usages` (an `after_create` callback) turns that into `PromptVersionUsage` rows (`task`, `prompt_version`, `request_key`). `Rewrite#generating_task`/`Translation#generating_task` (new `has_many :tasks, as: :target` reverse of the existing polymorphic `Task#target`) find the task that produced them; a new shared `admin/shared/_prompt_usages` partial (rendered on the Rewrite/Translation/Task admin show pages) lists "`body` → Rewrite — Body (v3)" etc., linking to the current prompt page. **Since `Task.enqueue_*` always calls `Prompt.current_version`, every newly generated task automatically uses the latest prompt version** — no code changes needed elsewhere to pick that up.
- New `prompts`/`prompt_versions`/`prompt_version_usages` tables (migration `20260705000003`). Schema updated manually per project rules (`db/schema.rb` bumped to `2026_07_05_000003`, `bin/rails db:test:prepare` run — not `db:migrate`); production DB still needs `bin/rails db:migrate` and then `bin/rails db:seed` (or `Prompt.seed_defaults!` via `bin/rails runner`) to populate the initial prompt content — until then, `Task.enqueue_*`/`ArticleRewriter.requests` etc. raise `ActiveRecord::RecordNotFound`.
- 382 tests green (12 new: `PromptTest`, `Admin::PromptsControllerTest`, plus a `TaskTest` case asserting `enqueue_rewrite` links its two requests to the current `rewrite_body`/`rewrite_title` prompt versions). `bin/rails zeitwerk:check` clean.

### Added — Telegram admin notification bot with a 6-option inline-button workflow (migration `20260705000002`)

- **New Telegram bot, separate from the per-channel publishing bots** (`TelegramChannel`/`TelegramPoster`): whenever a translate or refine `Task` completes and its translation becomes the active version — i.e. news ready for a human decision — `Task#complete!` calls the new `TelegramAdminNotifier.notify`, which DMs a configured admin/editor chat with the Persian title/body preview and an inline keyboard offering all 6 requested actions: **request rewrite**, **request retranslation**, **request refine**, **publish to a Telegram channel** (opens a channel-picker submenu), **publish/unpublish on the news portal**, and **mark for manual edit by editors**. New `TelegramAdminBot` config module (credentials-first-then-ENV, mirrors `Llmarkt`/`MailerConfig`: `telegram_admin_bot_token`/`telegram_admin_chat_id`/`telegram_admin_webhook_secret`); no-ops (no message sent) when unconfigured.
- **Inbound webhook**: `POST /api/telegram_admin/webhook` (`Api::TelegramAdminController`) receives Telegram's `callback_query` button taps, authenticated by the `X-Telegram-Bot-Api-Secret-Token` header (constant-time compare against `TelegramAdminBot.webhook_secret`) rather than the worker bearer token or a signed URL token, since Telegram itself is the caller. `TelegramAdminNotifier.handle_callback` (mirrors the existing `LlmarktSubmitter` pattern of one service owning both the outbound call and its matching inbound callback) dispatches the tapped action, reusing the exact same logic as the equivalent admin-UI controller actions (`OllamaServer.pick` + `Task.enqueue_rewrite`/`enqueue_translate`/`enqueue_refine`, `TelegramPoster`/`TelegramPost`, `Translation#archive!`/`unarchive!`), then edits the Telegram message in place (new state + a confirmation banner via `answerCallbackQuery`) and records a `TelegramAdminNotification` row (chat id, message id, last action, who actioned it, when) for audit. `bin/rails telegram_admin:set_webhook`/`:delete_webhook` rake tasks register/unregister the webhook URL with Telegram (`secret_token:` included).
- **New `needs_manual_edit` flag on `Translation`** backs the "mark for manual edit" action end-to-end, not just as a one-way Telegram button: `/admin/translations` shows a "Needs edit" badge + filter toggle, and the translation show page shows a banner with a "Clear flag" button (new `POST .../toggle_manual_edit` route/action) — so a flag set from Telegram is visible and reversible from the web admin, and vice versa.
- New `telegram_admin_notifications` table (translation, chat_id, message_id, status, last_action, actioned_by, actioned_at). Schema updated manually per project rules (`db/schema.rb` bumped to `2026_07_05_000002`, `bin/rails db:test:prepare` run — not `db:migrate`); dev/prod DBs still need `bin/rails db:migrate`.
- 370 tests green (25 new: `TelegramAdminBotTest`, `TelegramAdminNotifierTest`, `Api::TelegramAdminControllerTest`, plus `Translation`/`Task` coverage for the manual-edit flag and the admin-bot notify hook). `bin/rails zeitwerk:check` clean; `rubocop` clean on all new/changed files. Smoke-tested live against a disposable copy of the test DB (real server, real login, real HTTP requests): `/admin/translations` renders the "Needs edit" badge and filter, the translation show page renders the manual-edit banner + "Clear flag" button, and `POST .../toggle_manual_edit` correctly flips the flag and re-renders. The Telegram side (send/receive against the real Bot API) was verified via stubbed `Telegram::Bot::Client` unit/controller tests only, following this codebase's existing `TelegramPosterTest` convention — not exercised against a live bot token in this session.

### Fixed — llmarkt job submission was silently broken (every task falling back to the local Ollama worker)

- Cross-checked our integration against the live spec at `https://www.llmondemand.com/api-docs/v1/swagger.yaml` (same API contract as `llmarkt.codehospital.com`, just the vendor's own docs domain). Found that the `priority:`/`timeout_seconds:` keyword arguments added to the `LlmarktClient.submit_job` call in `LlmarktSubmitter#submit_request` (previous commit) were never added to `LlmarktClient.submit_job`'s own method signature, which had no `priority:`/`timeout_seconds:` keywords and no `**kwargs` catch-all. Every real call raised `ArgumentError: unknown keywords: :timeout_seconds, :priority`, silently rescued by `submit_task`'s `rescue StandardError`, rolling the task back to `pending` — so **every task since that commit was falling through to the Ollama worker fallback instead of running on llmarkt**, and (since no task ever got an `external_job_id`) priority changes/retries were never mirrored to llmarkt either, even though that sync code (`Task#reprioritize!` → `LlmarktSubmitter.update_priority` → `PATCH /jobs/:id/priority`) was itself correct.
- `LlmarktClient.submit_job` now accepts optional `priority:`/`timeout_seconds:` keywords and includes them in the `POST /jobs` body when present, matching the documented `JobCreateRequest` schema.
- The test suite didn't catch this because `LlmarktSubmitterTest` stubbed `LlmarktClient.submit_job` with `->(**) { ... }`, which swallows any keyword arguments regardless of the real method's signature. Added `LlmarktSubmitterTest#"submit_task posts priority and timeout_seconds through the real submit_job signature"`, which stubs only the HTTP layer (via WebMock) and lets the real `submit_job` method run — this is the test that would have caught the mismatch. Also added direct `LlmarktClientTest` coverage for `priority`/`timeout_seconds` passthrough (present and absent).
- Also found and fixed a related mismatch: the vendor's current docs name the webhook signature header `X-LLMOnDemand-Signature`, but `Api::LlmCallbacksController` only checked the older `X-Vibe-Signature` name. Now checks `X-LLMOnDemand-Signature` first, falling back to `X-Vibe-Signature` for compatibility, so a callback is accepted either way. 345 tests green (4 new).

### Added — Admin bootstrap credentials + Resend sender email movable into Rails credentials

- New `AdminBootstrap` service module (`app/services/admin_bootstrap.rb`) mirrors the `Llmarkt`/`MailerConfig` credentials-first-then-ENV pattern for the one-time bootstrap admin: `credentials.admin_username`/`admin_password`/`admin_email`, falling back to `ADMIN_USERNAME`/`ADMIN_PASSWORD`/`ADMIN_EMAIL`. `db/seeds.rb` now reads through it instead of `ENV` directly. `config/initializers/required_env.rb`'s boot-time presence check now accepts either source too — kept deliberately self-contained (no reference to the autoloaded `AdminBootstrap` constant) since `config/initializers/*.rb` files run before the app's autoloader is set up (see the Fixed entry below).
- `MailerConfig.from_address` now reads `credentials.sender_email` / `ENV["SENDER_EMAIL"]` (renamed from `mailer_from_address`/`MAILER_FROM_ADDRESS`) to match the key name actually used in this app's credentials. `.env.example`/README updated to match.
- New `AdminBootstrapTest` (credentials-over-ENV precedence, ENV fallback, `configured?`). Verified live via `bin/rails runner` in development that the app boots and fully resolves `AdminBootstrap`/`MailerConfig`/`ActionMailer::Base` settings from Rails credentials alone, with no ENV vars set at all. 341 tests green (3 new).

### Fixed — `NameError: uninitialized constant MailerConfig` on boot (`rake db:migrate`, `bin/rails server`, etc.)

- `config/initializers/action_mailer.rb` referenced `MailerConfig`/`Llmarkt` (autoloaded `app/services/` constants) directly at the top level of the initializer. At that point in Rails' boot sequence the main Zeitwerk autoloader isn't set up yet, so any autoloaded app constant raises `NameError` — confirmed this is a general boot-time gotcha (not specific to the new file) by reproducing the identical failure with the pre-existing `Llmarkt` constant referenced the same way. Fixed by wrapping the whole initializer body in `Rails.application.config.to_prepare { ... }`, which runs once after the autoloader is fully active (and again on each reload in development); verified via `bin/rails runner` that `ActionMailer::Base.perform_deliveries`/`.smtp_settings`/`.default_url_options` all still end up set correctly. 338 tests still green.

### Added — User emails + "forgot password" via Resend (migration `20260705000001`)

- **`users.email`** column (unique, required, lowercase-normalized, format-validated). `db/seeds.rb`'s bootstrap admin now also needs `ADMIN_EMAIL` (added to `config/initializers/required_env.rb`'s required list alongside `ADMIN_USERNAME`/`ADMIN_PASSWORD`); `/admin/users` create/edit forms gained an email field.
- **Password reset via Rails' built-in `generates_token_for`** (no separate tokens table): `User` calls `generates_token_for :password_reset, expires_in: 20.minutes do password_salt&.last(10) end` — folding `password_salt` (from `has_secure_password`) into the signature means a token is automatically invalidated the moment the password changes, including by using the token itself. New public (unauthenticated) `Admin::PasswordResetsController` (`layout false`, like the login page) — `new`/`create` for the "forgot password?" email-entry form, `edit`/`update` (looked up via `User.find_by_token_for`) for setting a new password. `create` always redirects with the same message regardless of whether the email matched an account, so it can't be used to enumerate registered users. "Forgot password?" link added under the login form.
- **`UserMailer#password_reset`** (new `app/mailers/`, HTML + text views, `layouts/mailer`) emails the reset link (`edit_admin_password_reset_url`).
- **Resend SMTP relay for outgoing mail** — enabled `action_mailer/railtie` (was commented out; no mail had been sent from this app before). New `MailerConfig` service module mirrors `Llmarkt`'s credentials-first-then-ENV pattern (`resend_api_key`/`RESEND_API_KEY`, `mailer_from_address`/`MAILER_FROM_ADDRESS`); `config/initializers/action_mailer.rb` sets `smtp_settings` (`smtp.resend.com:587`, username `"resend"`, password = the API key) and `default_url_options` (host/port/protocol parsed from `Llmarkt.app_base_url`) only when configured — `perform_deliveries` stays off otherwise, so the reset flow still runs end-to-end without erroring when Resend isn't set up yet. `config/environments/test.rb` uses the `:test` delivery method (asserted via `ActionMailer::Base.deliveries`/`assert_emails`); `development.rb` gets a `localhost:3000` `default_url_options` fallback. `bin/docker-entrypoint` now also runs `bin/rails db:seed` on boot (idempotent) so the bootstrap admin actually gets created on a fresh deploy.
- Tests: new `UserMailerTest`, `Admin::PasswordResetsControllerTest` (send/no-send for known vs. unknown vs. disabled email, valid/invalid/expired-by-use token, mismatched confirmation), `User` email validation tests; `test/test_helper.rb` factories and other direct `User.create!` calls updated with unique emails. 338 tests green (15 new).
- NOTE: dev/prod DBs still need `bin/rails db:migrate` (not run here per project rules) for the `email` column, then `ADMIN_EMAIL` must be set before `bin/rails db:seed`/first boot.

### Added — Editor accounts, roles, and a "who did what" audit trail (migrations `20260704000001`, `20260704000002`)

- **`User` model + multi-account login**: replaces the single `ADMIN_USERNAME`/`ADMIN_PASSWORD` env-var login with a real `users` table (`has_secure_password`, `role` — `admin`/`editor`, `active`). `Admin::SessionsController` now authenticates against `User.authenticate` and stores `session[:user_id]`; `ApplicationController#current_user` resolves it. `ADMIN_USERNAME`/`ADMIN_PASSWORD` are now only a one-time bootstrap: `db/seeds.rb` creates the first admin from them when the `users` table is empty (also wired into the Docker entrypoint's boot sequence, `bin/rails db:seed` — idempotent). `ApplicationCable::Connection` and its test updated to the same `session[:user_id]` check.
- **Roles**: `admin` keeps full access; `editor` is redirected (with an alert) away from infrastructure/config pages — Feeds, Telegram Channels, Ollama Servers, House Keeping, IP Geolocations, Users, and the new Activity Log — via a shared `Admin::BaseController#require_admin!` before_action. Editors keep the full editorial workflow: Dashboard, Articles, Rewrites, Translations, Task queue, Analytics, and the (read-only) Telegram Posts log. The admin sidebar and dashboard stat cards hide admin-only links/cards for editors.
- **`/admin/users`** (admin-only): list/create/edit accounts, set role and display name, reset a password (blank = keep current), and enable/disable via a toggle button (same pattern as the existing Feed/Channel toggles). A model validation (`User#at_least_one_active_admin_remains`) blocks demoting or disabling the last active admin, so nobody can lock everyone (including themselves) out.
- **"Who did what" + full version history via [PaperTrail](https://github.com/paper-trail-gem/paper_trail)** (new `bcrypt` + `paper_trail` gems, new `versions` table): `has_paper_trail` added to `Article`, `Rewrite`, `Translation`, `Feed`, `TelegramChannel` (excluding the bot `token` from snapshots), `OllamaServer`, and `User` (excluding `password_digest`). `ApplicationController` sets `PaperTrail.request.whodunnit` to `current_user.id` on every request (nil/"AI worker / system" for background changes made outside a request, e.g. a worker completing a Task). Rewrite/Translation show pages gain an **Edit history** panel (`admin/rewrites/_history`, `admin/translations/_history`) listing every past version with who made it and the prior text (via `version.reify`). New `/admin/activity_logs` (admin-only) is a system-wide, paginated audit log across every tracked model, filterable by model type or user, with links to the current record (or "(deleted)" when it's gone). Shared `VersionsHelper` (`version_actor`, `version_record_path`) backs both views.
- `config/application.rb` sets `config.active_record.yaml_column_permitted_classes` (adds `ActiveSupport::TimeWithZone`/`ActiveSupport::TimeZone` to Rails' default) — required for `version.reify` to deserialize timestamp attributes from the YAML-serialized `versions.object` column under Rails' safe YAML loader.
- Test suite: `test/test_helper.rb` gains `create_admin_user`/`create_editor_user`/`log_in_as` helpers (replacing the old ENV-var + hardcoded-credential `log_in` duplicated in every controller test); all existing admin controller tests migrated to it. New `UserTest`, `Admin::UsersControllerTest`, `Admin::ActivityLogsControllerTest`, plus editor-forbidden-page tests on Feeds/Housekeeping and edit-history tests on Rewrites/Translations. 323 tests green (29 new).
- NOTE: dev/prod DBs still need `bin/rails db:migrate` (not run here per project rules) to create the `users`/`versions` tables, then `bin/rails db:seed` to bootstrap the first admin account from `ADMIN_USERNAME`/`ADMIN_PASSWORD`.

### Added — Full NYT RSS catalog in the seed data

- `Feed::NYT_FEEDS` expanded from the curated 7-feed starter set to the complete catalog listed on https://www.nytimes.com/rss (74 feeds, verified reachable): World (+Africa/Americas/Asia Pacific/Europe/Middle East), U.S. (+Education/Politics/The Upshot), N.Y./Region, Business (+Energy & Environment/Small Business/Economy/DealBook/Media & Advertising/Your Money), Technology (+Personal Tech), Sports (+Baseball/College Basketball/College Football/Golf/Hockey/Pro Basketball/Pro Football/Soccer/Tennis), Science (+Space & Cosmos), Health (+Well Blog), Climate (+Weather), Arts (+Art & Design/Book Review/Dance/Movies/Music/Television/Theater/Lens Blog), Style (+Fashion & Style/Dining & Wine/Love/T Magazine), Travel, Marketplace (Jobs/Real Estate/Autos), Other (Obituaries/Times Wire/Most E-Mailed/Most Shared/Most Viewed), and all 14 Opinion columnists + Sunday Opinion. `db/seeds.rb`/`seed_nyt_feeds!`/the admin "Seed NYT Feeds" button are unchanged — they just now populate the full catalog instead of 7 feeds.
- The NYT `/rss` page's own "Travel" link (`www.nytimes.com/services/xml/rss/nyt/Travel.xml`) 301-redirects to `rss.nytimes.com`; since `FeedFetcher` fetches with `follow_redirects: false` (by design, for SSRF safety), used the canonical `rss.nytimes.com` URL directly instead. "Environment" (Science section) and "Climate" (Climate & Weather section) are the same feed on nytimes.com — kept once as "Climate" (a second hash entry with the same URL would just no-op in `seed_feeds!`, silently losing one of the two names).
- Added a `Feed` test asserting every `NYT_FEEDS` URL is unique and on an allowed NYT host; updated the seed-count tests to assert against `Feed::BBC_FEEDS.size`/`Feed::NYT_FEEDS.size` instead of hardcoded numbers so they don't need touching every time the catalog grows. 294 tests green (1 new).

### Added — Single-feed fetch with a new/updated/skipped-reason report

- `/admin/feeds` now has a per-row **Fetch** button (`POST /admin/feeds/:id/fetch`, `Admin::FeedsController#fetch`) that fetches just that one feed synchronously and re-renders the index with a "Fetch results" panel: New/Updated/Skipped badge counts, plus a table of every skipped entry with its title and reason (e.g. "already up to date", "title starts with ignored prefix \"Watch:\"", a validation error, or the raw fetch error if the request itself failed — shown as a failure banner instead of crashing the page).
- `FeedFetcher#fetch_with_report(feed)` (used only by this new path) parses the same entries as `#fetch` but returns every one, tagging ignored entries with `Article.ignore_reason` instead of silently dropping them; it never raises — allowlist/HTTP/parse failures come back as `error:` so the admin page can show a friendly banner. `#fetch` (used by the existing bulk `FeedIngestor.run` / `bbc:fetch`) is unchanged. `Article.ignore_reason(title, url)` is the new source of truth; `Article.ignorable?` is now defined in terms of it.
- `FeedIngestor.run_one(feed)` is the single-feed counterpart to `.run`: existing articles are now refreshed (`title`/`description`/`published_at`) when the feed entry changed — via Active Record's own dirty-tracking (`article.changed?`) rather than manual diffing — and are reported as "already up to date" when nothing changed. `.run` (bulk/automatic ingestion) is untouched: still create-only, still returns a plain integer count.
- Renamed the disallowed-host error text from the internal class name (`BbcFeedFetcher`/`NytFeedFetcher`) to a friendly `source_label` ("BBC"/"NYT") since it's now shown directly in the admin UI, not just logged.
- Added `Article` ignore-reason tests, `FeedFetcher#fetch_with_report` tests (ignored-with-reason, disallowed host as `error:`, HTTP error as `error:`), `FeedIngestor.run_one` tests (new+task, update, skip-unchanged, fetch error), and controller tests for the `fetch` action (success report + failure banner). 293 tests green (12 new). Smoke-tested live: fetching an intentionally-misconfigured feed showed "Failed: Feed URL ... is not an allowed BBC host"; fetching a real NYT feed showed "New: 20, Updated: 0, Skipped: 0", then re-fetching the same feed showed "New: 0, Updated: 0, Skipped: 20" with every row explained as "already up to date".

### Added — NYT feeds alongside BBC (migration `20260703000001`)

- Feeds now carry a `source` column (`"bbc"` / `"nyt"`, default `"bbc"`, validated against `Feed::SOURCES`) so the app can ingest more than one publisher.
- Extracted the shared RSS-fetching logic (host allowlist check, `Feedjira` parse, `Article.ignorable?` filtering, error rescue/logging) out of `BbcFeedFetcher` into a new `FeedFetcher` base class; `BbcFeedFetcher` and the new `NytFeedFetcher` (`allowed_hosts`: `rss.nytimes.com`, `www.nytimes.com`) are now thin subclasses that only declare their own allowlist.
- `Feed::NYT_FEEDS` mirrors `BBC_FEEDS`' categories (Top Stories, World, U.S., Business, Technology, Science, Health) pointing at the classic `rss.nytimes.com/services/xml/rss/nyt/*.xml` feeds (verified reachable). `Feed.seed_nyt_feeds!` seeds them (idempotent, same pattern as `seed_bbc_feeds!`); both now share a private `Feed.seed_feeds!(definitions, source:)` helper. `db/seeds.rb` seeds both sources.
- `FeedIngestor.run` now picks the fetcher per-feed via `FETCHER_CLASSES` keyed on `feed.source` (unknown/blank source falls back to `BbcFeedFetcher` for pre-migration rows) instead of hardcoding `BbcFeedFetcher` for every enabled feed.
- Admin `/admin/feeds`: added a "Seed NYT Feeds" button (`seed` action now reads `params[:source]`), a sortable Source column/badge, and a Source `<select>` (`Feed::SOURCES`) on the new/edit form so manually-added feeds can be routed to the right fetcher.
- Added `NytFeedFetcherTest` (mirrors `BbcFeedFetcherTest`: allowlist/scheme rejection, successful parse + `Article.ignorable?` filtering, HTTP-error swallowing), `Feed` model tests for `seed_nyt_feeds!`/source validation/default, and a `FeedIngestor` test asserting BBC vs. NYT feeds are routed to their respective fetcher. 281 tests green (10 new).
- NOTE: dev/prod DBs still need `bin/rails db:migrate` (not run here per project rules) before the `source` column and NYT routing take effect; until then all feeds behave as `source: "bbc"` via the in-memory default.

### Added — Bulk actions on Articles, Rewrites, and Translations listing pages

- `/admin/articles`, `/admin/rewrites`, and `/admin/translations` each gain a row-checkbox column, a "select all" header checkbox, and a bulk-action bar above the table (mirroring the existing Task Queue bulk-priority UI):
  - Articles: **Rewrite** (`bulk_rewrite`) and **Translate** (`bulk_translate`) — same server/model selection (`OllamaServer.pick`) and same rewrite-fallback logic (latest completed rewrite, else pass-through original) as the existing single-article actions.
  - Rewrites: **Rerun** (`bulk_rerun`) — re-queues a rewrite task per selected row using that row's own server/model, same as the single Rerun button.
  - Translations: **Retranslate** (`bulk_rerun`) and **Refine** (`bulk_refine`) — retranslate reuses each row's own server/model; refine uses `OllamaServer.pick(:refine)`.
  - All six new controller actions are POST collection routes; each redirects back with a notice/alert (empty selection or no configured server → alert).
- Extracted the per-page "select all + live counter" JavaScript (previously duplicated inline on the Tasks page) into one generic, data-attribute-driven function in the admin layout (`initBulkSelectGroups`): a `data-bulk-select-all="<group>"` checkbox drives any `.bulk-select[data-bulk-group="<group>"]` checkboxes and an optional `data-bulk-count="<group>"` counter. The Tasks page bulk-priority UI now runs on this shared script instead of its own copy (behavior unchanged).
- Each bulk form uses one `form_with` per page with per-button `formaction` (Turbo respects the HTML `formaction` attribute) so a single checkbox selection can be routed to different actions (e.g. Translations' Retranslate vs. Refine) without duplicating the checkbox list.
- Added controller test coverage for all six actions (selection required, server-required alerts, correct task counts created) plus a manual smoke test in the browser (login → select two articles → bulk Rewrite → notice + tasks created and visible on `/admin/tasks`). 271 tests green.

### Added — Task priority changes and retries are mirrored onto llmarkt

- Pulled the live spec from https://llmarkt.codehospital.com/api-docs and implemented the two job-management endpoints it exposes beyond job submission: `PATCH /jobs/{id}/priority` (signed delta, only while the job is still `pending` on their side) and `POST /jobs/{id}/retry` (requeues a `failed` job in place — same `job_id`). Added `LlmarktClient.update_job_priority(job_id, delta)` / `LlmarktClient.retry_job(job_id)`, with their own request/error tests in `llmarkt_client_test.rb`.
- Added `LlmarktSubmitter.update_priority(task, delta)` / `.retry_task(task)` — best-effort wrappers (same style as `submit_task`): no-op and return `false` when llmarkt is disabled, the task was never submitted there (`external_job_id` blank), or the remote call errors (e.g. the llmarkt-side job already moved past `pending`/`failed`); errors are logged, never raised.
- `Task#reprioritize!` now also calls `LlmarktSubmitter.update_priority` with the same ±1 delta after saving the local `priority` column, so both the single-task priority arrows and `Admin::TasksController#bulk_prioritize` (now iterating tasks via `reprioritize!`/computed per-task deltas instead of a raw `update_all`) push the change to llmarkt when applicable.
- Added `Task#retry!`: prefers requeuing the *same* llmarkt job in place (keeps `job_id`, keeps any responses already recorded for earlier steps in a chained request) when the task has an external job id and the retry call succeeds; falls back to the existing plain local `requeue!` (Ollama worker fallback) otherwise. `Admin::TasksController#retry` now calls this instead of `requeue!` directly.
- `Task#mark_claimed!` now also clears `error_message` (on both the task and its target) since it's reused by `retry!` to bring a task back to `claimed` after a successful llmarkt retry.
- Full suite green (259 runs, 0 failures) including new coverage in `task_test.rb`, `llmarkt_submitter_test.rb`, `llmarkt_client_test.rb`, and `tasks_controller_test.rb`.

### Added — Task list on the admin article show page

- The admin article show page (`/admin/articles/:id`) now has a **Tasks** section listing every `Task` targeting one of the article's rewrites/translations: id (linked to `admin_task_path`), kind, server/model, status badge, external llmarkt job id (or "—"), created-at, and a Retry/Cancel button for failed/pending tasks.
- `Admin::ArticlesController#show` now builds `@article_tasks` (all tasks, newest first) and derives `@task_by_target` from it, replacing the old single-purpose `queue_tasks_by_target` query (renamed `queue_tasks_for_article`) so both views share one query.
- Added controller tests: kind/status/external-job-id rendering, and the "—" placeholder when a task has no external job id yet.

### Added — Delete action for cached IP geolocations in admin

- `admin/ip_geolocations` now supports `DELETE` (route added as `only: %i[index destroy]`, `admin_ip_geolocation_path`). Each row in the index table has a "Delete" button (`turbo_confirm` prompt) that removes the cached `IpGeolocation` row and redirects back with a notice.

### Added — Paginated page views on the admin article show page

- `Article has_many :article_views, dependent: :destroy`. The admin article show page (`/admin/articles/:id`) now has a **Views** section below Translations: a paginated (30/page via the standard `Pagy::Method` + `admin/shared/pagination` partial), newest-first table of every recorded view with its viewed-at time, edition (FA/EN), country (flag + name), and city.
- Added controller/view tests covering: rendering country/city, the "No views recorded yet." empty state, and pagination kicking in past the first page.

### Added — `ArticleView` now stores country name, city name, and country code

- `article_views` gains `country_name` and `city_name` columns (migration `20260701000002_add_country_name_and_city_name_to_article_views`; `db/schema.rb` updated manually, version bumped to `2026_07_01_000002`, per project migration policy). The existing `country_code` column is kept (still used by the Analytics group-by) but is now *derived*, not fetched directly.
- `ArticleView.track!` now resolves an IP to `[country_name, city_name]` (via the `IpGeolocation` cache / geolocation service, unchanged) and derives `country_code` from the name via the new shared `Country.code_for_name` lookup, storing all three on the row.
- Extracted the ISO-code ⟷ name table (previously duplicated as `ApplicationHelper::COUNTRY_NAMES`) into a plain `Country` model/module (`app/models/country.rb`) with `Country.name_for(code)` / `Country.code_for_name(name)`, since it's now needed by both a model (`ArticleView`) and a view helper. `ApplicationHelper#country_name` / `#code_for_country_name` now delegate to it; behavior and the existing `application_helper_test.rb` coverage are unchanged.
- Full suite green (235 runs, 0 failures) after a manual smoke test confirming first-lookup vs. cache-hit paths both populate `country_name`/`city_name`/`country_code` correctly.

### Fixed — `ApplicationHelper#country_flag` reverse-lookup bug + full test coverage

- `country_flag` called a non-existent `Hash#get_code_by_value` and then discarded its result, always falling through to the 🌐 fallback for anything that wasn't already a 2-letter code — broken by the switch to storing full `country_name` values (e.g. `"United States"`) in the new IP-geolocation cache instead of 2-letter codes.
- Replaced with a real reverse lookup: `country_flag` now accepts either a 2-letter ISO code or a full country name (case-insensitive, whitespace-tolerant) and resolves it to the correct flag emoji via a new memoized `code_for_country_name` helper.
- Added `test/helpers/application_helper_test.rb`: full coverage of `country_flag`, `code_for_country_name`, `country_name`, and `sort_link` (23 tests) — codes vs. full names, case/whitespace handling, unknown/nil/blank inputs, and `sort_link`'s direction-toggle/indicator/query-param-preservation behavior. Full suite green (235 runs, 0 failures).

### Added — Local IP geolocation cache + admin listing

- New `ip_geolocations` table + `IpGeolocation` model: a local cache of IP → country lookups. `ArticleView.geolocate_ip` now checks this cache first and only calls the geolocation HTTP service on a cache miss, storing the result (including "no country" resolutions) so a given IP is fetched at most once. Cache hits bump a `lookups_count` and refresh `last_used_at` via a single `UPDATE` (no validations/callbacks). Concurrent first-lookups of the same IP are handled by rescuing `RecordNotUnique`.
- The HTTP call was extracted into `ArticleView.fetch_country_from_service`, which raises on transport/parse errors so a failed call is never cached as a spurious "no country" result.
- New admin page **IP Geolocations** (`/admin/ip_geolocations`, sidebar link): sortable, paginated table of every cached IP with its country (flag + name), lookup count, last-used and cached-at timestamps, plus an IP/country search box and summary cards (cached IPs, resolved-to-country, total lookups served).
- Migration `20260701000001_create_ip_geolocations`; `db/schema.rb` updated manually (version bumped to `2026_07_01_000001`) per project migration policy.

### Fixed — Worker status server `log` ArgumentError

- `handle_status_request` and `start_status_server` were calling `log(message)` with one argument, but `log` requires `level, message` — crashing the status-server thread with `ArgumentError: wrong number of arguments (given 1, expected 2)`. Changed both call sites to use the `error(msg)` convenience wrapper.

### Added — llmarkt webhook signature verification (X-Vibe-Signature)

- The llmarkt grid now signs every webhook with `X-Vibe-Signature: sha256=<HMAC-SHA256 of the raw body, keyed with the API key>`. `Api::LlmCallbacksController` now verifies this header (constant-time, `ActiveSupport::SecurityUtils.secure_compare`) **before** any processing and returns `401` on a missing/invalid/mismatched signature — so callbacks are authenticated both by the signed URL token (routing) and the HMAC (payload authenticity).
- `Llmarkt.webhook_signature` / `Llmarkt.valid_webhook_signature?` implement the HMAC; rejected when the API key is absent.
- Webhook tests extended: valid-signature path plus rejection for missing / wrong / body-mismatched signatures. 212 tests green.
- (Other endpoints in the updated API doc — blob upload, list/cancel/retry jobs, models, usage — were intentionally not implemented; this integration only submits jobs and receives webhooks.)

### Fixed — Worker status page missing after parallel-worker refactor

- The status HTTP server (`TCPServer` on `STATUS_PORT`, default 4567) was accidentally dropped when the worker was refactored to the parallel multi-worker edition; the implementation was replaced with placeholder comments.
- Restored the full status server — adapted for the new `CONFIG`/`STATE` structure: `CONFIG.status_bind/status_port/app_url/default_ollama_url/concurrency`, `snapshot[:active_tasks]` (keyed by worker id) instead of the old single `snapshot[:current]`, and `snapshot[:models_cache]` instead of the old flat models list.
- Status page now shows an **Active workers** table (one row per in-flight task) and the history table gains a **Worker** column.
- Both `/` and `/status.json` endpoints work again.

### Added — llmarkt (vibeearning) LLM Grid as the primary LLM backend (webhook-based)

- New integration that submits each enqueued `Task` to the **llmarkt** grid API (`llmarkt.codehospital.com`) and receives results via a **webhook**, replacing the polling Ollama worker as the *primary* execution path. The worker stays as a **fallback** for any task that can't be submitted.
- **`Llmarkt`** (`app/services/llmarkt.rb`) — config + signed-token helpers. Reads `llmarkt_api_url` / `llmarkt_api_key` / `app_base_url` (+ optional `llmarkt_model_match`) from **Rails credentials**, falling back to the `LLMARKT_API_URL` / `LLMARKT_API_KEY` / `APP_BASE_URL` / `LLMARKT_MODEL_MATCH` env vars. `enabled?` is true only when url + key + app base url are all present.
- **`LlmarktClient`** (`app/services/llmarkt_client.rb`) — thin HTTParty client for `POST {api_url}/jobs` (bearer auth, `model_match` default `family`), raising `LlmarktClient::Error` on any failure.
- **`LlmarktSubmitter`** (`app/services/llmarkt_submitter.rb`) — runs a Task's multi-step request chain one job at a time. Each job's `webhook_url` carries a tamper-proof signed token (`Rails.application.message_verifier("llmarkt")`) encoding the task id + request key, so the callback needs no other auth and no job-mapping table. `{{key}}` placeholders are substituted from earlier outputs; system+user messages are flattened into a single prompt. Out-of-order / duplicate callbacks are ignored.
- **`Api::LlmCallbacksController`** + route `POST /api/llm_callbacks` — public webhook (authenticated solely by the signed token, *not* the worker bearer). `completed` → record output and advance the chain (or `task.complete!`); `failed` → `task.fail!`; invalid token → 401; unknown task → 404.
- **Auto-submit on enqueue** — `Task#after_create_commit :submit_to_llmarkt` submits the task as soon as it's created. On success the task is marked `claimed` (the worker won't pick it up); if llmarkt is disabled or submission fails, the task is left `pending` for the worker fallback. Errors never break enqueue.
- **Schema** — migration `20260622000001` adds `tasks.external_job_id` (+ index) to track the in-flight llmarkt job id. NOTE: run `bin/rails db:migrate` on dev/prod (test DB prepared via `db:test:prepare`).
- `.env.example` documents the new (credentials-preferred) settings. 211 tests green (14 new across `LlmarktClient`, `LlmarktSubmitter`, and the webhook controller).

### Fixed — Unpublishing an article from the Farsi portal no longer removes it from the English portal

- "Unpublish from portal" on the article admin page previously called `Article#archive!` (setting `archived: true`), which hid the article from both the Farsi and English public portals.
- The action now archives the article's **translations** instead (`translations.update_all(archived: true)`). This removes it from the Farsi portal (which shows translations), while the article itself remains visible in the English edition (as an `ArticleStory`).
- "Republish to Farsi portal" correspondingly unarchives all translations (`update_all(archived: false)`).
- Button label updated to "Unpublish from Farsi portal" / "Republish to Farsi portal" to make the scope explicit.
- Button state now driven by `@farsi_portal_visible` (whether any non-archived completed translation exists) rather than `@article.archived?`.

### Fixed — Worker process exited after SHUTDOWN_GRACE × concurrency seconds

- The main thread was immediately calling `thread.join(15)` on every worker right after spawning them. After all timeouts expired (e.g. 30 s with 2 workers), the main thread exited and Ruby killed all worker threads mid-task with no log output.
- Fix: the main thread now loops `sleep(1) until $shutdown` to stay alive, and only enters the grace-period joins after a SIGINT/SIGTERM is received.

### Fixed — Worker shutdown now logs the reason it stopped

- `trigger_shutdown` gains a `reason:` keyword and logs `Shutdown triggered: <reason>` before interrupting threads, so the cause is always visible in the output.
- Signal traps pass the signal name: `SIGINT (Ctrl-C)` or `SIGTERM`.
- Each worker thread logs `Stopped — reason: <reason>` on exit instead of the bare `Stopped`.
- The `Interrupt` rescue in the worker loop records `$shutdown_reason` so threads report why they broke out.
- The `StandardError` rescue in the worker loop now logs a 5-line backtrace for easier root-cause diagnosis.
- `when 401` in `claim_and_run` replaced `abort` (which printed to STDERR unformatted and killed the process) with a proper `error(...)` log + `trigger_shutdown` + `raise Interrupt`, giving all threads a chance to clean up.
- The 401 `warn` for unexpected HTTP responses now includes the response body prefix for context.

### Added — Admin unpublish/republish for articles and translations

- **Article-level unpublish**: renamed the "Archive article" button on the article show page to **"Unpublish from portal"** / **"Republish to portal"** for clearer intent — the same `archived` flag that drives portal visibility is used.
- **Translation-level unpublish**: added **"Unpublish"** button (with confirmation) on every completed translation card in the article show page; unpublishing a translation hides it from the public portal while the previous (older, non-archived) translation is shown instead. An **"Unpublished"** badge with dimmed card styling marks affected cards.
- **Translation republish**: archived (unpublished) translations gain a **"Republish"** button on the article show page and a dismissible alert + button on the translation show page.
- `Translation#unarchive!` method added; `POST /admin/translations/:id/unarchive` route and `Admin::TranslationsController#unarchive` action wired up.
- Translations index: archived rows now display an **"Unpublished"** badge in the Active column and a muted `table-secondary` row style.
- 197 tests green.

### Fixed — Worker now terminates immediately on Ctrl-C / SIGTERM

- Signal traps now call `trigger_shutdown`, which sets `$shutdown = true` **and** raises `Interrupt` on every worker thread via `Thread#raise`. This interrupts threads blocked inside long Ollama HTTP calls (up to `OLLAMA_TIMEOUT` seconds) so the process exits without hanging.
- `claim_and_run` gains a `rescue Interrupt` clause that reports the in-flight task as failed to the Rails API (best-effort) before re-raising so the thread exits.
- The worker loop catches `Interrupt` with a clean `break` instead of logging it as an error.
- `$worker_threads` promoted from a local to a global so the signal trap can reach it.
- `Thread#join` is now called with a 15-second grace period (`SHUTDOWN_GRACE = 15`) — any thread still alive after that is abandoned and the process exits.

### Changed — Stale task reclaim window reduced to 15 minutes

- `Task::STALE_AFTER` changed from `1.hour` to `15.minutes`; claimed tasks not reported back within 15 minutes are automatically returned to `pending` status on the next `claim_next!` poll or `bbc:reclaim_stale` rake invocation.


### Fixed — Translator uses rewritten title + no placeholder brackets

- `ArticleTranslator.requests` now uses `rewrite.rewritten_title` (falling back to `rewrite.article.title` for older rewrites without one) as the title input, so the LLM translates the rewritten headline rather than the raw BBC original.
- Added rule 8 to `prompt`: the model is explicitly forbidden from inserting brackets, placeholders, or annotations (e.g. `[نام]`, `[اطلاعات ناقص]`) for missing information — it must translate only what is given and omit the rest.
- Output rule extended: "No brackets, placeholders, or annotations of any kind."
- 197 tests green.



### Added — Separate rewritten title and body from ArticleRewriter (migration `20260621000001`)

- `ArticleRewriter` now sends two sequential LLM requests instead of one: `body` (rewrite the article body from the original title + description) and `title` (rewrite the headline from the rewritten body, using a `{{body}}` placeholder that the worker substitutes at runtime).
- `ArticleRewriter.process` returns `{ rewritten_title:, content: }` instead of a plain string; `Task#complete!` for `"rewrite"` tasks uses `.merge(status:)` to store both fields, matching the translate/refine pattern.
- New `rewritten_title` string column on `rewrites` (migration `20260621000001`; run `bin/rails db:migrate` on dev/prod then `bin/rails bbc:backfill_slugs` is not needed here).
- Worker gains `{{key}}` placeholder substitution: each request's messages are scanned for `{{prior_key}}` patterns and replaced with the accumulated response before the Ollama call.
- Admin rewrite show page and article show page now display `rewritten_title` above the body when present.
- 197 tests green.



### Fixed — Retry button now uses Turbo Stream for in-place updates

- Changed `data: { turbo_stream: true }` to `data: { turbo: true }` on the "Retry" button in `_task.html.erb` so the POST request includes the proper Turbo Stream Accept header (`text/vnd.turbo-stream.html`), ensuring the response is handled by Turbo Stream instead of the HTML fallback route.

### Changed — Retry button on failed tasks uses Hotwire in-place update

- Clicking "Retry" on the `/admin/tasks?status=failed` page now updates only the affected table row via Turbo Stream — no page refresh or redirect.
- Extracted the task `<tr>` into `admin/tasks/_task.html.erb` (with `id: dom_id(task)`) so it can be re-rendered and swapped in by `retry.turbo_stream.erb`.
- `Admin::TasksController#retry` now responds to `turbo_stream` (inline row replace) as well as `html` (fallback redirect for non-Turbo requests).
- 14 tasks controller tests still green.

### Changed — Worker now runs N parallel threads (default 4)

- `WORKER_CONCURRENCY` env var (default `4`) controls how many worker threads run simultaneously. Each thread independently claims and processes tasks from the Rails queue.
- `WorkerState` refactored from single-task tracking to a `@active_tasks` hash keyed by `worker_id` (`"worker-1"` … `"worker-N"`). All public methods (`begin_task`, `set_current_request`, `finish_task`) now accept `worker_id:`.
- **Shared Ollama model cache with cooldown**: `claim_models_refresh?` atomically claims the refresh slot for one thread per `MODELS_REFRESH_INTERVAL` (30 s); all other threads reuse the cached model list, eliminating redundant `/api/tags` calls under concurrency.
- **Thread-safe logging**: `LOG_MUTEX` serialises `puts` calls; each log line is prefixed with `[HH:MM:SS][worker-N]` so per-thread activity is easy to follow.
- **Graceful shutdown**: `trap("INT")` / `trap("TERM")` set `$shutdown = true`; `interruptible_sleep` replaces bare `sleep` so threads wake within 1 second of the signal, finish any in-flight Ollama call, then exit cleanly. Main thread calls `threads.each(&:join)`.
- **Status page updated**: "Current activity" replaced by a "Workers (M/N active)" table showing every slot (idle or processing, with task ID, kind, model, step progress, elapsed time); history table gains a "Worker" column; JSON `/status.json` adds `concurrency` and `active_tasks` array.
- 197 Rails tests green; worker syntax verified (`ruby -c`).

### Added — Fragment caching for the news portal (no migrations)

- `ArticleStory` PORO now implements `cache_key` + `cache_key_with_version` (delegating to its `article`) so Rails' `cache` helper can fingerprint it alongside AR models.
- `NewsHelper#news_sidebar_cache_key` computes a stable, short fragment key for the sidebar from the sum of each sidebar story's `updated_at` epoch plus the total story count.
- Fragment caches added across all story-card partials and the article body:
  - `_post_item.html.erb` — `cache [story, story.article, news_lang, image_url, show_excerpt]`
  - `_overlay_card.html.erb` — `cache [story, story.article, news_lang, image_url, hero, tile]`
  - `_module_lead.html.erb` — `cache [story, story.article, news_lang, image_url, eager]`
  - `_sidebar.html.erb` — `cache news_sidebar_cache_key(...)` wrapping both the latest-news list and the category-count widget
  - `show.html.erb` — `cache [@translation, @article, news_lang, @image_url, @tags.join(",")]` wraps the article `<h1>`, image, body, tags, and source link
- `content_for` blocks and the breadcrumb nav on `show` remain outside the fragment and run every request (they populate layout `<head>` slots).
- Cache keys auto-bust on any AR `updated_at` change; no explicit TTL needed (the existing 10-min story-pool TTL serves as the outer backstop).
- Fragment caching is **off** by default in development — run `bin/rails dev:cache` to enable. Production already has `config.action_controller.perform_caching = true`.
- 197 tests green.

### Added — SEO, Google, bot, and LLM optimisations for the public news portal

**Google**
- `<meta name="robots" content="index, follow, max-snippet:-1, max-image-preview:large">` added site-wide.
- `<link rel="sitemap">` discovery tag added to every page head.
- `article:published_time`, `article:modified_time`, `article:section`, and `article:tag` Open Graph meta properties emitted on article show pages.
- `<meta name="author" content="BBC News">` added to show pages for E-E-A-T signals.
- JSON-LD on show pages upgraded to a `@graph` containing a `NewsArticle` (with `ImageObject`, `author`, `isAccessibleForFree`, `url`) and a `BreadcrumbList` (home → category → article).
- `WebSite` + `SearchAction` JSON-LD added to the homepage so Google can index a sitelinks search box.
- `ItemList` JSON-LD on the homepage lists the top 10 published stories.
- `Organization` JSON-LD (with logo) emitted on every page for Knowledge Graph identity.
- `og:image:alt` and `og:locale:alternate` added to Open Graph meta.
- `hreflang x-default` link added alongside the existing `fa`/`en` alternates.
- Hero and first-module-lead images upgraded to `loading="eager" fetchpriority="high"` for Core Web Vitals (LCP). All other images stay `loading="lazy"`.
- `<time datetime="ISO 8601">` elements wrap every story timestamp for structured date semantics (index, show, partials).
- `<link rel="preconnect" href="https://cdn.jsdelivr.net">` + `dns-prefetch` added to reduce CDN connection time.
- `<meta name="theme-color">` added for mobile browser UI.

**LLM / AI bots**
- `GET /llms.txt` (new route + `NewsController#llms`) serves an English plain-text site summary following the llmstxt.org convention — what the site is, section map, URL patterns, crawling guidance, JSON-LD inventory.
- `robots.txt` updated: explicit `Allow` blocks for `GPTBot`, `OAI-SearchBot`, `ChatGPT-User`, `PerplexityBot`, `anthropic-ai`, `Claude-Web`, `Applebot`, `Amazonbot`, `cohere-ai`, `CCBot`; all bots now see `Disallow: /admin` and `Disallow: /api`.

**197 tests green.**

### Changed — Friendly slugs for public news URLs (no numeric IDs)

- Public story URLs no longer contain a numeric article/translation ID.
  - Persian translations: `/news/عنوان-خبر` (was `/news/123-عنوان-خبر`)
  - English article stories: `/en/news/a-bbc-article-title` (was `/en/news/a456-bbc-article-title`)
- Migration `20260619000001` adds a unique `slug` string column to both `translations` and `articles`.
- `Translation` and `Article` models auto-generate a slug from the Persian/English title via `before_save :ensure_slug`; collisions are resolved with `-2`, `-3`, … suffixes.
- `Translation#seo_param` returns the stored slug (falls back to old `id-slug` format before migration runs so the site degrades gracefully).
- `ArticleStory#seo_param` returns `"a-<article-slug>"` (the `"a-"` prefix distinguishes untranslated article stories from translation slugs in `NewsController#show`).
- `NewsController#show` resolves all four URL formats: new slug, old `id-slug`, new `a-slug`, old `a<id>-slug`; old-format URLs 301-redirect to the canonical slug URL automatically.
- Admin portal-preview buttons updated to use `ArticleStory.new(article).seo_param`.
- New rake task `bin/rails bbc:backfill_slugs` populates the slug column for pre-existing rows (run once after `db:migrate`).
- 197 tests green.

### Fixed — Section header "more" link alignment in both portal editions

- `.block-title` converted from float-based layout to `display: flex; justify-content: space-between` so the "more ›" / "بیشتر ›" link always sits at the far end of the header row, opposite the category label.
- `float: left` was putting the link on the wrong side in LTR (English); flexbox handles RTL and LTR correctly without direction-specific overrides.
- Removed the mobile `float: none; display: block` override that was compensating for the float.

### Changed — English edition served under /en/ URL prefix

- All English-edition public URLs now use a `/en/` path prefix (`/en/news/…`, `/en/search`, `/en/category/…`, `/en` homepage) instead of `?lang=en` query params.
- Achieved by wrapping news routes in `scope "(:lang)", constraints: { lang: /en/ }` — `lang` is now an optional URL path segment, so `default_url_options { lang: "en" }` produces `/en/…` paths automatically.
- Added `GET /en` as the named `en_root` route for the English homepage.
- `lang_switch_url` helper updated to swap `/en` path prefix instead of the `?lang=` query param.
- Added `home_path`/`home_url` helpers for edition-aware homepage links.
- All `news_path`/`news_url`/`category_path` calls converted to keyword-argument form (`id:`, `category:`) since `(:lang)` is now the first URL segment.
- All tests and admin portal-preview links updated accordingly. 197 tests green.

### Fixed — Admin articles search routes by script (English vs Farsi)

- Farsi/Arabic-script queries (detected via Unicode range) search `translations.translated_title` via a LEFT JOIN + `.distinct`.
- Latin/English queries search `articles.title` and `articles.description` (BBC source fields) as before — no translation join.
- Previously English terms were also searching translated Farsi fields (or vice versa), mixing results across languages.

### Added — Jalali (Shamsi) date display in Persian news portal

- All calendar dates in the Persian edition now display in the Jalali calendar with Persian (Eastern Arabic) digits — e.g. "۲۸ خرداد ۱۴۰۵".
- `NewsHelper` gains three new methods: `gregorian_to_jalali` (pure-Ruby arithmetic conversion, no gem), `to_persian_digits` (converts ASCII digits to ۰–۹), and `jalali_date_string` (formats a Date/Time as a full Jalali string).
- `story_timestamp` now calls `jalali_date_string` for stories older than 7 days in the Persian edition; relative counts ("X دقیقه پیش" etc.) also use Persian digits for consistency.
- The topbar current-date display in `layouts/news.html.erb` uses `jalali_date_string` instead of `l(Date.current, format: :long)` in the Persian edition.
- English edition unchanged. 19 tests green.


### Added — Cancel button on pending tasks

- New `POST /admin/tasks/:id/cancel` route and `Admin::TasksController#cancel` action.
- Cancelling a pending task calls `fail!("Cancelled by admin")`, marking the task `failed`
  and its rewrite/translation target `error` (non-destructive — retryable from the Tasks page).
- Cancel button (red outline, confirm dialog) now appears next to every pending task row
  in the `/admin/tasks` index table.
- Cancel button also appears inline (next to the priority steppers) on `/admin/articles/:id`
  for any pending rewrite or translation task attached to that article.
- Only pending tasks can be cancelled; the action redirects back with an alert for any
  other status. 192 tests green.



### Added — Case-insensitive search + news portal search + keyword analytics

**Case-insensitive search across all admin listing pages**
- All `LIKE` queries in admin controllers now use `LOWER(col) LIKE LOWER(:q)`, making
  search case-insensitive on both SQLite (dev/test) and PostgreSQL (production).
  Affected controllers: `Admin::ArticlesController`, `Admin::RewritesController`,
  `Admin::TranslationsController`, and `Admin::TasksController`.

**Search for the public news portal**
- New `GET /search` route (`news#search`, named `news_search_path`).
- A search bar (input + submit button) appears in a slim bar between the masthead and
  main navigation on every public page. The search form uses `GET` so URLs are
  shareable and bookmarkable.
- FA edition searches `translations.translated_title` and `translations.translated_body`
  (case-insensitive); EN edition searches `articles.title` and `articles.description`.
  Results are capped to 30, de-duplicated to one story per article, and rendered with
  the existing `_post_item` partial including thumbnails.
- UI strings for the search feature added to `NewsHelper::UI_STRINGS` in both FA and EN.

**Search keyword analytics**
- New `search_queries` table (migration `20260618000002`): `keyword`, `edition`, `results_count`,
  `created_at`. Run `bin/rails db:migrate` on dev/prod to activate.
- `SearchQuery` model with `track!` class method (silently swallows errors if the table
  is absent, so the portal never breaks before migration).
- Every successful search call records the (normalised, lowercase) keyword, the edition,
  and the result count.
- Admin analytics dashboard gains a **Total searches** summary card and a **Top search keywords**
  table (top 20 by frequency, with quick FA/EN portal links per keyword, period-filtered
  like all other analytics). The card and table are hidden until the `search_queries`
  table exists.

### Added — Bump-priority shortcut for untranslated articles + IP geolocation fallback

**Admin articles index — bump priority when no FA translation exists**
- When a row has no published Persian translation, the 🇮🇷 portal link is replaced by
  an **⬆ FA** button (orange outline). Clicking it calls the new
  `POST /admin/articles/:id/bump_priority` action, which increments `priority + 1` on
  every pending Task tied to that article's rewrites and translations in one SQL UPDATE,
  then redirects back with a flash count. If no pending tasks exist, an alert is shown.

**ArticleView — IP geolocation fallback via Supabase edge function**
- `extract_country` now tries CDN headers first (Cloudflare / CloudFront / generic),
  then falls back to querying the Supabase `messagram` geolocation function with the
  client IP (`request.remote_ip`). Local/loopback IPs are skipped. Timeouts: 2 s open,
  3 s read. All errors are rescued and logged; the view never breaks on a slow or
  failing geo call.

### Added — Mobile-friendly portal, admin portal shortcuts, click-based priority, and analytics

**Mobile-friendly news portal (both FA and EN editions)**
- Viewport meta updated to `viewport-fit=cover` for notch phones.
- `col-lg-8/4` → `col-md-8/4` so the sidebar renders alongside content from tablet width.
- Mobile CSS overrides (`≤575px`): reduced hero card height (460→280px), smaller overlay
  titles, compact masthead/menu, tighter container padding, hidden topbar social icons.
- Sidebar gets a top separator when it stacks below the main column on mobile.

**Admin — mobile-friendly layout**
- Added a sticky dark top bar (hamburger `☰` + brand label) that appears only on
  `<768px` screens; the sidebar (`#adminSidebar`) toggles open/closed via a tiny JS
  function. Sidebar closes automatically when the user taps a nav link.

**Admin — portal preview shortcuts on articles**
- Articles index: each row now has 🇮🇷 (Persian portal, if a published translation
  exists) and 🌐 (English portal) icon buttons that open the story in a new tab.
  The controller preloads one translation per displayed article to avoid N+1.
- Articles show: "🇮🇷 Persian portal" and "🌐 English portal" buttons added to the
  top action bar. `@portal_translation` is set from the already-loaded translations
  list (no extra query).

**Click-based task priority bump**
- `NewsController#show` calls `bump_pending_task_priorities` after resolving the
  story: finds all pending Tasks whose target is a Rewrite or Translation of this
  article and runs a single `UPDATE … priority = priority + 1`. Readers clicking
  through to a story signal demand, moving its worker pipeline up the queue.

**Page-view analytics**
- New migration `20260618000001_create_article_views` (run `bin/rails db:migrate`
  to activate): `article_views` table with `article_id`, `translation_id`,
  `country_code` (2-char), `edition` (`fa`/`en`), `created_at`; indexed on
  `[article_id, created_at]`, `country_code`, and `created_at`.
- `ArticleView` model with `track!` class method called from `NewsController#show`.
  Country code is detected from Cloudflare (`CF-IPCountry`), CloudFront
  (`CloudFront-Viewer-Country`), or generic CDN (`X-Country-Code`) headers.
  Errors are logged and swallowed so a missing table never surfaces to readers.
- `Admin::AnalyticsController#show` (route `GET /admin/analytics`) aggregates
  total views, FA vs EN breakdown, top 15 countries, top 15 articles by views,
  and a daily sparkline — all scoped to a selectable period (7 / 30 / 90 days).
  Shows a migration-missing banner if the table doesn't exist yet.
- `ApplicationHelper` gains `country_flag(code)` (ISO→flag emoji via regional
  indicator characters) and `country_name(code)` (code→English name table).
- "📊 Analytics" added to the admin sidebar under Infrastructure.

### Fixed — Login page no longer shows admin menus
- `Admin::SessionsController` rendered its self-contained login view inside the
  `admin` layout, so the admin sidebar menus appeared to unauthenticated
  visitors on the login screen. Switched the controller to `layout false`.

### Added — Untranslated news visible in the English edition
- The English (`?lang=en`) edition of the public site now also surfaces recent,
  non-archived articles that have **no completed Persian translation yet**, so
  fresh BBC news shows up before the rewrite/translate worker pipeline finishes.
  The Persian edition is unchanged (translated stories only).
- New `ArticleStory` PORO wraps a raw `Article` in the Translation-story
  interface the news views use (`article`, `article_id`, `translated_title`,
  `translated_body`, `created_at`, `updated_at`, `seo_param`); its "translated"
  accessors fall back to the original English article fields.
- `NewsController#story_pool` merges these `ArticleStory` items into the pool for
  the English edition (capped, newest-first). `news#show` resolves an
  `"a<id>-slug"` param to an untranslated article story (digit-prefixed params
  remain translation stories).

### Added — Bilingual public news site + controller caching
- The public site is now bilingual. A `lang` query param selects the edition
  (`fa` default, `en`); `NewsController#set_news_lang` resolves it and
  `default_url_options` carries `?lang=en` across every generated link so the
  reader stays in the same edition. The English edition shows the **original**
  BBC article (article `title` + `description`); Persian shows the
  translation/refinement.
- New `NewsHelper` edition layer: `news_lang`/`english_edition?`,
  `news_ui(key)` (per-edition UI chrome strings), `story_title`/`story_body`
  (edition-aware content accessors), `category_name` + `CATEGORY_NAMES_EN`,
  localized `nav_categories`, English `story_timestamp`, and `lang_switch_url`
  (toggle to the other edition preserving the query string). Views/partials
  (`index`, `show`, `_overlay_card`, `_post_item`, `_module_lead`, `_sidebar`,
  `layouts/news`) now read through these helpers.
- Layout switches `<html lang/dir>` (RTL Vazirmatn ⇄ LTR Bootstrap), masthead,
  menu, footer and date formatting per edition, adds a top-bar language toggle,
  emits `og:locale` + reciprocal `hreflang` alternates; `show` JSON-LD uses the
  edition's `inLanguage`; `sitemap.xml` lists `fa`/`en` `xhtml:link` alternates.
- `NewsController#latest_translation_per_article` (the per-page story pool —
  loads every published translation + article/feed and sorts in Ruby) is now
  cached in `Rails.cache` (Solid Cache), keyed on a cheap content version
  (`story_pool_cache_key`: max translation/article `updated_at` + published
  count) with a 10-minute TTL backstop, so it recomputes only when the
  underlying data changes. The pool is language-agnostic (the edition only
  affects which fields views read). Added bilingual + caching tests; 188 green.
- Fixed a stale Subresource Integrity hash on the RTL Bootstrap stylesheet in
  `layouts/news` that was silently blocking it in the Persian (RTL) edition —
  so the Bootstrap grid/menu never loaded and categories rendered out of place.
  Corrected the `bootstrap.rtl.min.css` `integrity` to the actual published
  digest and gave the LTR `bootstrap.min.css` its verified SRI hash too.

### Added — Prioritize button on pending tasks on the article page
- `/admin/articles/:id` now shows the up/down priority stepper next to any
  rewrite/translation whose queue task is still pending. `ArticlesController#show`
  loads `@task_by_target` (the Task driving each rewrite/translation) and the
  rewrite/translation card headers render the shared `admin/tasks/_priority_controls`
  partial; `prioritize` already `redirect_back`s, so it returns to the article.
- Fixed two `chain_refine` refactor regressions that raised `ArgumentError`:
  `ArticlesController#multi_translate` passed the removed `chain_autopost:` kwarg
  (now `chain_refine: false`) and `Task#chain_refine!` called `enqueue_refine`
  with `ollama_server:` instead of `server:`. Added a translate→refine chain test
  and article-page prioritize-button tests. 184 tests green.
- (`chain_refine` column + `20260617000001_add_chain_refine_to_tasks` migration
  were already present and applied.)

### Changed — Public site brought closer to the tagDiv "Newspaper" demo
- Per-category color coding (the signature tagDiv look): new
  `NewsHelper::CATEGORY_COLORS` + `category_color`/`category_style` helpers feed
  an inline `--cat` custom property so each category's labels and section
  headers adopt their own accent (world=green, business=orange, tech=blue,
  science=purple, health=pink, uk=teal, top=red) instead of one global red.
- Homepage hero is now a mosaic "big grid": one large lead card plus up to four
  overlay tiles in a 2×2 grid (was one large + two stacked). Overlay cards gain
  a `tile` size and uppercase category labels.
- Homepage category sections are now full modules: a large lead post (big image,
  big title, excerpt) followed by a thumbnail list, with a colored block header
  and a "بیشتر ›" (more) link to the category page (was a flat list). New
  `news/_module_lead` partial; post-item thumbnails get a hover zoom.
- `news#show` article block adopts its category color too. No schema/route
  changes; all SEO preserved. 181 tests green.

### Changed — Public site redesigned as a Newspaper-style magazine
- Rebuilt the public news layout to mirror the tagDiv "Newspaper" demo: a top
  bar (date + social), centered masthead logo, a dark category menu bar (red
  active accent), a two-column body (content + sidebar), and a dark footer —
  all RTL/Persian with the Vazirmatn font and a red accent (#dd3333).
- Homepage: a hero block (one large featured story + two stacked, with category
  labels and titles overlaid on the images) followed by per-category section
  blocks (thumbnail-left post lists). Sidebar shows "latest news" + category
  counts. New category pages at `GET /category/:slug` (added `category` route)
  filter the main column to one feed category; the menu/sidebar link to them.
- Reusable partials `news/_overlay_card`, `_post_item`, `_sidebar`; new helper
  `nav_categories`/`story_time`. `news#show` restyled (breadcrumb, overlaid
  category label, full-width figure, tags) and now shares the sidebar. SEO
  (friendly URLs, meta, OG/Twitter, JSON-LD, sitemap) preserved. Added category
  + hero tests; updated index/show tests to the new markup. 181 tests green.

### Added — Admin House Keeping: abort all pending tasks
- New `/admin/housekeeping` page (sidebar item under Infrastructure) with an
  "Abort all pending tasks" action. `Task.abort_pending!` marks every pending
  task `failed` ("Aborted by admin") and stops its rewrite/translate/refine
  target (status → error); it's non-destructive (re-queue from the Tasks page)
  and leaves claimed/completed tasks and `feature`/`tag` anchor targets
  untouched. Added `Admin::HousekeepingControllerTest`.

### Added — SEO: friendly URLs, meta tags, structured data, sitemap
- Friendly public URLs: `Translation#seo_param` builds `"<id>-<persian-slug>"`
  (id prefix so `params[:id].to_i` recovers the PK on PostgreSQL — no slug
  column). `to_param` is deliberately NOT overridden, so admin routes keep the
  numeric id. `NewsHelper#news_story_path/url` build the public links.
- `news#show` 301-redirects any non-canonical slug to the canonical URL to avoid
  duplicate-content indexing.
- News layout `<head>` now emits per-page `<title>`, meta description, canonical
  link, Open Graph + Twitter Card tags (with the article image when present);
  `news#show` adds `NewsArticle` JSON-LD structured data.
- Added `GET /sitemap.xml` (homepage + every published story) and a dynamic
  `GET /robots.txt` (so the `Sitemap:` directive uses the real request host;
  the static placeholder `public/robots.txt` was removed). Added SEO tests.

### Added — AI-generated tags for news articles
- New `TagGenerator` service + `tag` Task kind: `bbc:tag` enqueues one tag task
  per untagged translated article; the worker runs the LLM request (Persian
  title+body → up to 6 short Persian topic tags) and the parsed tags are cached
  per article in Rails.cache (`article_tags/<id>`, 30-day TTL — no schema
  change). `news#show` renders the tags as chips. `tag` tasks anchor on the
  translation as a read-only target (never change its status).
- Added `TagGeneratorTest` + tag-kind `TaskTest` cases + a show-page tags test.

### Added — AI-selected featured stories + homepage thumbnails
- Homepage thumbnails: `news#index` resolves each story's image via
  `ArticleImageFetcher.call_many` (cache-first, cache misses fetched with
  bounded concurrency) and renders them on the lead + story cards.
- `FeaturedSelector` chooses which stories are featured: a heuristic (high-impact
  categories, newest first) is used immediately and as a fallback, while
  `bbc:feature` enqueues a `feature` Task whose LLM request asks the model to
  pick the most newsworthy article IDs; the worker's choice is cached
  (`featured_article_ids`, 3-day TTL) and takes precedence. The homepage shows a
  ★ ویژه lead + featured cards above the rest.
- `feature` Task kind is targetless in spirit (anchors on a candidate only to
  satisfy the NOT NULL target; never mutates it). Worker needs no changes — it
  is kind-agnostic. Added `FeaturedSelectorTest` + feature-kind `TaskTest` cases.

### Added — Article main image on the public news page
- `news#show` now displays the article's main image, read from the `og:image`
  meta tag of its original BBC source page via the new `ArticleImageFetcher`
  service. The lookup is SSRF-guarded (BBC host allow-list) and cached in
  Rails.cache / Solid Cache for a week (misses cached too), so each source page
  is fetched at most once — no schema change, the image is resolved on demand.
- Added `NewsControllerTest` (index latest-per-article + archived exclusion;
  show with/without an image, source page stubbed via WebMock). 154 tests green.

### Added — Public BBC-Persian-style news site
- New unauthenticated public front end at the site root showing the latest
  translated/refined Persian news, styled after BBC Persian (RTL, Vazirmatn
  font, dark header with BBC mark, lead story + two-column story grid).
- `NewsController#index` lists one story per article — the most recently created
  completed, non-archived translation that has Persian text — so a finished
  refinement (a `Translation` with `prompt_name: "refine"`) supersedes the
  translation it improved. `#show` renders the full translated article with a
  link back to the original BBC source.
- Routes: `root` now points to `news#index` (was a redirect to `/admin`);
  added `resources :news, only: %i[index show]`. Admin remains at `/admin`.
- Added `app/views/layouts/news.html.erb` (public layout), `news/index` +
  `news/show` views, and `NewsHelper` (Persian category names + relative
  "x ago" timestamps).

### Added — Worker interface design document
- Added `worker_design.md`: a self-contained specification/prompt describing the
  full worker API contract (endpoints, task payload schema, requests/responses
  format, authentication, model filtering, stale reclaim, lifecycle, chaining,
  and an implementation checklist) so any other Rails app can implement the same
  interface and be served by the same `worker/worker.rb` client.

### Added — Worker status page
- `worker/worker.rb` now serves a self-contained status page over a stdlib-only
  HTTP server (`TCPServer`/`socket`, no web framework, no new gems — only added
  `require "socket"`, `"cgi"`, and `"time"`).
- New thread-safe `WorkerState` class tracks the current phase
  (`starting`/`idle`/`processing`/`error`), the in-flight task with per-request
  progress (`request 2/3 — <key>`), completed/failed totals, last poll time,
  and a rolling 50-entry history of finished tasks (kind, model, status,
  duration, finish time, error).
- Ollama discovery refactored into `fetch_ollama_models` which reports
  reachability separately from the model list; the status page shows a
  reachable/unreachable badge, last-checked time, and the available models.
- Endpoints: `GET /` (auto-refreshing HTML dashboard, light/dark aware) and
  `GET /status.json` (machine-readable snapshot); unknown paths return 404.
- New config: `STATUS_PORT` (default `4567`) and `STATUS_BIND` (default
  `0.0.0.0`). If the port is busy the worker logs a warning and continues
  without the status page. `$stdout.sync` enabled for live log streaming.
- `worker/README.md` documents the status page, JSON endpoint, and new env vars.

### Fixed — Action Cable tests and stream name clarification
- Added `test/channels/application_cable/connection_test.rb` with 3 cases:
  anonymous connection rejected, `admin_logged_in: false` rejected, valid session accepted.
- Added 5 broadcast tests to `task_test.rb` (include `ActionCable::TestHelper`) covering
  `mark_claimed!`, `complete!` (rewrite & translate), `fail!`, and isolation (no bleed to
  other articles).
- Tests revealed that `broadcast_refresh_to` routes through Turbo's `stream_name_from`,
  which returns the raw string `"article_<id>_tasks"` — not the `"turbo:streams:…"` prefix
  that `broadcasting_for` returns. `assert_broadcasts` must use the raw name directly.
- 147 tests green.

### Fixed — TranslationRefiner uses separate prompts for title and body
- Replaced the single shared `SYSTEM_PROMPT` with `TITLE_PROMPT` and `BODY_PROMPT`.
- `TITLE_PROMPT` instructs the LLM to output only a short refined headline with no body.
- `BODY_PROMPT` instructs the LLM to output only the refined body text with no title.
- This prevents the LLM from bleeding content between the two fields (e.g. generating
  a full article when given only a headline, or prepending a title to the refined body).
- `debug_curl_title` and `debug_curl_body` updated to use the matching prompt.
- 139 tests green.

### Added — Action Cable live updates on article show page
- When a worker claims, completes, or fails a task belonging to an article,
  the article show page now automatically refreshes via Action Cable + Turbo
  Streams — no manual page reload needed to see updated rewrite/translation
  statuses and content.
- Enabled `action_cable/engine` in `application.rb` (was commented out).
- Added `config/cable.yml` with the `async` adapter for all environments.
- Created `app/channels/application_cable/connection.rb` — rejects anonymous
  connections; allows connections with a valid admin session
  (`session[:admin_logged_in]`).
- Created `app/channels/application_cable/channel.rb` — base channel stub.
- Mounted `ActionCable.server` at `/cable` in `config/routes.rb`.
- `Task#mark_claimed!`, `Task#complete!`, and `Task#fail!` each call a private
  `broadcast_article_refresh` helper that invokes
  `Turbo::StreamsChannel.broadcast_refresh_to("article_<id>_tasks")`.
- Article show view adds `<%= turbo_stream_from "article_#{@article.id}_tasks" %>`
  to subscribe the browser to that stream; a `<turbo-stream action="refresh">`
  broadcast triggers a Turbo page refresh automatically.

### Added — Translate dropdown on each rewrite card
- Each completed rewrite card on the article show page now has a card footer with
  a translate form, so an operator can queue a translation for a specific rewrite
  without using the top-level multi-translate panel.
  - One translate target configured → single "with `<model>`" button.
  - Multiple translate targets → `<select>` dropdown + "Translate" button.
  - Posts to `multi_translate` with the rewrite's id pre-filled as `rewrite_id`;
    the controller uses it to translate from that exact rewrite.
- `translate_targets` computation moved before the rewrites loop so it is available
  in both the rewrite card footers and the translate panel (no duplication).
- 139 tests green.

### Changed — Simplified rewrite/translate buttons when only one target exists
- When exactly one server/model combination is configured for rewrites (or
  translations), the article show page now renders a single direct button instead
  of the collapsible multi-target panel with checkboxes.
  - Single rewrite target → "Rewrite with `<model>`" button, posts directly to
    `multi_rewrite` with the target pre-filled.
  - Single translate target → "Translate with `<model>`" button, posts directly to
    `multi_translate`; rewrite source auto-selected (latest completed rewrite, or
    original if none).
  - Multiple targets → unchanged collapsible panel with checkboxes.
- 139 tests green.

### Added — Post to Telegram dropdown on article show page
- Each completed translation card on `/admin/articles/:id` now has a card footer
  with a channel `<select>` dropdown and a "📤 Post" button, so an operator can
  post directly from the article page without navigating to the translation page.
- Channels already posted to show a "✓" prefix in the dropdown.
- `TranslationsController#post_to_channel` redirects use `redirect_back` (fallback:
  translation show page), so the action works from any originating page.
- `ArticlesController#show` now loads `@telegram_channels` and
  `@posted_channel_ids_by_translation` (single SQL batch query) for the card footer.
- 139 tests green.

### Added — Posted-article strikethrough + "Hide posted" filter on all content listings
- Article titles in every content listing show a strikethrough with dimmed opacity
  (`posted-title` CSS class) when the article's status is `"posted"` (i.e. it has
  been sent to Telegram), making it immediately obvious which articles are done.
  Covers: Articles, Rewrites, Translations, and Tasks index views.
- Added a **"Hide posted"** toggle filter to Articles, Rewrites, and Translations
  index pages (renders via the shared `filter_toggle` partial, composes with all
  existing filters and sort state).
  - Articles: `where.not(status: "posted")`
  - Rewrites / Translations: `where.not(articles: { status: "posted" })` (uses the
    existing `eager_load(:article)` JOIN — no extra query).
- 139 tests green.

### Added — Sortable columns on all listing pages
- All admin listing pages now have clickable, toggle-direction column headers:
  - **Articles**: Title, Feed, Published, Status (default: newest first)
  - **Rewrites**: Article, Model, Status, Created (default: newest first)
  - **Tasks**: Priority, Kind, Status, Attempts, Created (default: priority desc)
  - **Translations**: Article, Persian Title, Model, Active, Status, Created (unchanged)
  - **Feeds**: Name, Category, Status (default: name asc)
  - **Telegram Channels**: Name, Enabled, Autopost (default: name asc)
  - **Telegram Posts**: Channel, Status, Posted at (default: newest first)
  - **Ollama Servers**: Name, Status (default: name asc)
- Added generic `sort_link(column, label)` helper in `ApplicationHelper`; replaces
  the translations-specific `translation_sort_link` which has been removed from
  `Admin::TranslationsHelper`.
- Sort state (column + direction ▲/▼) is preserved across filter and search
  interactions; pagination is reset on sort change.
- Articles controller switches `includes(:feed)` → `eager_load(:feed)` to support
  JOIN-based sorting on `feeds.name`.
- Telegram Posts controller switches to `eager_load(:telegram_channel)` for
  channel-name sorting.
- 133 tests green.

### Changed — Worker is now a standalone Bundler app
- Added `worker/Gemfile` (Ruby ~> 3.3, `dotenv ~> 3.0`) making the worker an
  independent Bundler project with its own dependency manifest and lock file.
- Replaced the hand-rolled stdlib `load_dotenv` parser in `worker.rb` with the
  `dotenv` gem (`Dotenv.load`); behaviour is identical but more robust.
- Worker entry point updated to `bundle exec ruby worker.rb` (run from
  `worker/` directory).
- Updated `worker/README.md` to reflect new run command and gem requirement.

### Added — Worker model-aware task claiming
- **Worker** calls `GET /api/tags` on Ollama at startup of each poll cycle to
  discover locally available models (equivalent to `ollama list`), then passes
  them as `models[]` query params to `GET /api/tasks/next`.
- **`Task.claim_next!`** accepts an optional `models:` array; when present it
  filters pending tasks to those whose `model` is in the list, so a worker only
  ever claims tasks it can actually run. No models passed → any task is eligible
  (existing behaviour preserved).
- **`Api::TasksController#claim`** reads `params[:models]` and forwards to
  `claim_next!`; returns 204 (queue empty / no compatible tasks) when no match.
- Worker logs available models once per poll cycle; empty/unreachable Ollama
  falls back to "accept any task" gracefully.
- 125 tests green (6 new tests covering model-filter paths).

### Changed — PostgreSQL in production (via `DATABASE_URL`)
- Production now runs on **PostgreSQL**, configured entirely from the
  `DATABASE_URL` environment variable; development and test stay on SQLite.
- Gemfile: `pg` moved into a new `:production` group, `sqlite3` into
  `:development, :test`. Lockfile updated (pg 1.6.3).
- `config/database.yml`: production `primary` uses `adapter: postgresql` +
  `url: <%= ENV["DATABASE_URL"] %>`. The separate sqlite `cache` database was
  removed — **Solid Cache now lives in the primary database** (`config/cache.yml`
  production no longer sets `database:`).
- Solid Cache schema moved into the primary DB: new migration
  `20260609000001_create_solid_cache_entries` (+ `solid_cache_entries` in
  `db/schema.rb`); deleted the now-unused `db/cache_schema.rb`. **Run
  `bin/rails db:migrate`** on existing databases (the Docker entrypoint's
  `db:prepare` handles fresh production deploys).
- `Dockerfile`: install `postgresql-client` + `libpq-dev` (drop `sqlite3`),
  `BUNDLE_WITHOUT="development test"` so production installs `pg`, not `sqlite3`.
- `config/deploy.yml` + `.kamal/secrets`: `DATABASE_URL` wired as a Kamal secret;
  storage-volume comment updated; commented accessory example switched from MySQL
  to PostgreSQL. Documented in README and `.env.example`.

### Changed — Unified Task-style filters across Articles, Rewrites, Translations
- The Articles, Rewrites, and Translations index filters now match the Task
  Queue: **toggle filter buttons with live count badges** (click the active one
  to clear it) plus a **search box**, replacing the old dropdown/checkbox filter
  forms.
- Three reusable partials drive every filtered index:
  `admin/shared/_filter_group` (multi-value toggle buttons with optional
  `filtered/total` cross-counts and per-value badge colors),
  `admin/shared/_filter_toggle` (single on/off filter, e.g. "Show archived",
  "Active only"), and `admin/shared/_filter_search` (search box that preserves
  every other active filter/sort as hidden fields). Links are built with
  `url_for(request.query_parameters …)` so they compose, preserve sort/search,
  and reset pagination automatically. The Task Queue was refactored onto these
  same partials.
- **Articles**: status + feed toggle groups (with counts), "Show archived"
  toggle, title/description search. **Rewrites**: status toggle group, "Show
  archived" toggle, article-title/content search (now `eager_load(:article)`).
  **Translations**: status + model toggle groups, "Active only"/"Show archived"
  toggles, search — sortable columns unchanged. Controllers compute the
  per-dimension count hashes.
- Added `Admin::ArticlesControllerTest` and `Admin::RewritesControllerTest`
  (filter, search, archived-toggle, toggle-off coverage).

### Added — Request a rewrite from the translation page
- The translation detail page (`/admin/translations/:id`) now has a **"Rewrite
  article"** button that enqueues a fresh rewrite task for the translation's
  article (reusing the existing article `rewrite` action / `OllamaServer.pick`).
  Shown only when the translation has an article.

### Added — Translations index is filterable and sortable
- **Filters** on `/admin/translations`: free-text search (article title +
  Persian translated title), status, model (dropdown of distinct models), an
  "Active only" toggle, and the existing "Show archived" toggle. A "Clear" link
  appears when any filter is active.
- **Sortable columns.** Article, Persian Title, Model, Active, Status, and
  Created headers are clickable; each click toggles asc/desc and shows a ▲/▼
  indicator. Sorting is whitelisted to known columns (`SORT_COLUMNS`) and wrapped
  in `Arel.sql`; created-desc is the default and the stable tiebreaker.
- Sort links preserve active filters/search (and reset pagination); the filter
  form preserves the active sort via hidden fields. Article-column filtering and
  sorting use `eager_load(:article)` (single LEFT JOIN, no N+1). New
  `Admin::TranslationsHelper#translation_sort_link`.

### Changed — Task Queue status/kind filters are now toggles
- Clicking the **active** status or kind button clears that filter (returns to
  "all"); clicking an inactive one sets it. The redundant per-row "All" buttons
  were removed — toggling the active button off is the way to clear. Active
  buttons carry `aria-pressed="true"`. Filters still compose with each other and
  preserve the search query.

### Added — Task search, bulk priority, and stale-task reclaim
- **Search the queue by article text.** The Task Queue (`/admin/tasks`) has a
  free-text search that matches the target article's title/description. Because a
  task's `target` is polymorphic (Rewrite or Translation), the controller
  resolves matching article ids, then the rewrite/translation ids that point at
  them. Search composes with the status/kind filters and is preserved across
  filter links and pagination.
- **Bulk priority changes.** Row checkboxes + a select-all header let the admin
  pick many tasks and **Raise**/**Lower** their priority or **set an exact
  value** in one action (`PATCH /admin/tasks/bulk_prioritize`). Checkboxes are
  associated with the bulk form via the HTML `form=` attribute (no nested forms),
  and a small inline script drives select-all and the live selected-count.
- **Stale claimed tasks return to the queue.** A claimed task whose worker
  hasn't reported back within `Task::STALE_AFTER` (1 hour) is presumed dead and
  requeued to `pending`. `Task.claim_next!` reclaims stale tasks on every worker
  poll (self-healing), and `bin/rails bbc:reclaim_stale` (new rake task) covers
  the case where no worker is polling. Added a `(status, claimed_at)`-friendly
  `stale` scope and `reclaim_stale!`.
- Confirmed: **higher-priority tasks are claimed first** — `claim_next!` orders
  by `priority DESC, created_at ASC`.

### Added — Task priority
- **Admin can prioritize tasks.** New `priority` integer column on `tasks`
  (default `0`). The Task Queue (`/admin/tasks`) and the task detail page show a
  priority value with ▲/▼ steppers; raising a task's priority makes the worker
  claim it sooner. Steppers appear only while a task can still be claimed
  (pending or failed).
- **Worker claims by priority.** `Task.claim_next!` now orders by
  `priority DESC, created_at ASC` (new `by_priority` scope) instead of plain
  FIFO, so higher-priority tasks jump the queue while ties stay first-in-first-out.
  The queue list is ordered highest-priority-first, newest-first within a tier.
- New `PATCH /admin/tasks/:id/prioritize?direction=up|down` action backed by
  `Task#reprioritize!`; `priority` is validated as an integer.
- Migration `20260608000001_add_priority_to_tasks` adds the column plus a
  `(status, priority, created_at)` index for the claim lookup. **Run
  `bin/rails db:migrate` to apply it to your dev/prod databases.**
- Tests: claim-by-priority ordering, `reprioritize!` stepping, the `prioritize`
  controller action, and the index priority controls.

### Added — Task Queue kind filter + numbered pagination
- **Task Queue (`/admin/tasks`) is now filterable by kind** (rewrite / translate /
  refine) alongside the existing status filter. The two filters compose — picking
  a kind keeps the active status and vice versa — and the active button is
  highlighted. Each kind button shows a live count (`@kind_counts`).
- **Cross-filtered counts.** When a kind is selected, each status badge shows
  `filtered/total` (matching tasks of that kind / all tasks with that status);
  symmetrically, when a status is selected the kind badges show `filtered/total`.
  With no cross filter active, badges show the plain total.
- **Numbered pagination.** The shared pagination partial
  (`app/views/admin/shared/_pagination.html.erb`) now renders the page numbers
  between « and » (via `pagy.series`, with `…` gaps) instead of just a
  "Page X / Y" label.
- **Pagination preserves active filters.** Page links now carry the current query
  parameters (`status`, `kind`, search, etc.) forward, so paging through a
  filtered list no longer resets the filter. Fixes a latent issue affecting all
  paginated admin index pages (articles, rewrites, translations, telegram posts).
- Added `Admin::TasksControllerTest` covering kind filtering, combined
  kind+status filtering, and filter-preserving pagination.

### Added — Worker `.env` loading
- `worker/worker.rb` now loads configuration from a `.env` file sitting next to
  the script before reading its environment variables. Implemented with a small
  stdlib-only parser (`load_dotenv`) — no `dotenv` gem, keeping the worker
  dependency-free. Supports `#` comments, blank lines, an optional `export`
  prefix, and quoted values. Real environment variables take precedence over
  file values. Documented in `worker/README.md`.

### Changed — Replace the background job queue with a pull-based task queue + external worker
- **Removed the entire in-app job queue.** Deleted Solid Queue, Mission Control
  (`/admin/jobs`), and all five Active Job classes (`FetchFeedsJob`,
  `RewriteArticleJob`, `TranslateArticleJob`, `RefineTranslationJob`,
  `AutopostJob`). Removed the `solid_queue` and `mission_control-jobs` gems, the
  `queue` database (dev + prod), `config/recurring.yml`, `config/queue.yml`,
  `bin/jobs`, the `solid_queue` Puma plugin, and the `SOLID_QUEUE_IN_PUMA`
  wiring. The Rails app no longer depends on the `ollama-ai` gem and never calls
  Ollama directly.
- **New `Task` model** — a database-backed queue of LLM work
  (`kind`: rewrite/translate/refine). Each task drives an already-created target
  record (Rewrite or Translation) through `pending → claimed → completed/failed`.
  Tasks carry the model, the selected server's Ollama URL, and a list of chat
  `requests` (`{ key, messages }`); prompt logic stays in the Rails services.
- **Separate worker client** (`worker/worker.rb`, stdlib-only Ruby) — runs where
  Ollama lives, claims tasks over a protected API, calls Ollama, and posts
  results back. See `worker/README.md`.
- **Protected task API** (bearer token `WORKER_API_TOKEN`):
  `GET /api/tasks/next`, `POST /api/tasks/:id/complete`, `POST /api/tasks/:id/fail`.
  Constant-time token check; `401` without a valid token.
- **Admin Tasks UI** (`/admin/tasks`) replaces the old Jobs dashboard — filter by
  status/kind, inspect a task's requests/responses, and retry failed tasks.
- Services refactored into request-builders + result-processors:
  `ArticleRewriter`, `ArticleTranslator`, `TranslationRefiner` now expose
  `.requests(...)` and `.process(responses)` (no Ollama calls). `<think>` block
  stripping moved into `.process`.
- **Non-LLM periodic work moved out of the queue:** new `FeedIngestor` and
  `Autoposter` services. Feed fetching runs synchronously from the admin
  "Fetch now" button; both are exposed as `bin/rails bbc:fetch` and
  `bin/rails bbc:autopost` rake tasks for an external scheduler (system cron).
  A completed translate task still auto-posts inline (chaining preserved).
- Admin controllers now create `Task` records instead of enqueuing jobs; rerun /
  refine / multi-target actions create tasks.
- Tests: replaced the Active Job test with `FeedIngestorTest`; rewrote
  `ArticleRewriterTest` for the new interface; added `TaskTest` and
  `Api::TasksControllerTest`.

### Added
- Translate articles directly without a rewrite: new "Translate original (no rewrite)" action on the article page and an "Original article (no rewrite)" option in the multi-translate source dropdown. Implemented via `Article#original_rewrite!`, a pass-through rewrite holding the article's own text (`llm_model: "original"`), so the `translations.rewrite_id` NOT NULL constraint is satisfied with no schema change. The single-target "Translate" action also falls back to the original when no completed rewrite exists. Pass-through rewrites are hidden from the Rewrites list.

### Fixed
- Translation show page (`/admin/translations/:id`): added a link back to the source article
- Jobs page (`/admin/jobs`) now shows queued jobs in development: development now uses Solid Queue (`config.active_job.queue_adapter = :solid_queue` + `solid_queue.connects_to` a dedicated `queue` database, mirroring production), previously defaulted to in-memory `:async` which MissionControl cannot query
- Jobs page now uses the same admin sidebar layout as all other admin pages via a MissionControl layout override at `app/views/layouts/mission_control/jobs/application.html.erb`

### Changed — Development background jobs
- `config/database.yml` development is now multi-database (`primary` + `queue`), matching production; the queue store lives in `storage/development_queue.sqlite3` (loaded from `db/queue_schema.rb`)
- `bin/dev` sets `SOLID_QUEUE_IN_PUMA=true` so the Solid Queue supervisor/dispatcher/worker run inside Puma in development — jobs are both visible in `/admin/jobs` and processed without a separate `bin/jobs` process

### Added
- Job monitoring via Mission Control (`/admin/jobs`) — protected by existing admin session auth; linked in sidebar
- Articles index: free-text search field filters by title and description (persisted across filter resubmits)

### Fixed
- Translation show page: pass `server:` and `model:` to `ArticleTranslator.debug_curl_*` to fix 500 error; eager-load `ollama_server` in `set_translation`
- Rewrite show page: article title is now a clickable link to the article's admin page

### Changed — Remove hardcoded model constants
- Removed `REWRITE_MODELS`, `TRANSLATION_MODEL`, and `REFINE_MODELS` constants from all services — models are now exclusively sourced from `OllamaServer` records
- `model:` is now a required keyword on all service methods (`rewrite`, `translate`, `refine`) and all three jobs (`RewriteArticleJob`, `TranslateArticleJob`, `RefineTranslationJob`); jobs raise `ArgumentError` if called without a model
- Added `OllamaServer.pick(type)` — returns `[server, model]` for the first enabled server that has models of the given type; used by single-target dispatch in controllers and by `FetchFeedsJob`
- Single-target "Rewrite", "Translate", and "Refine" actions now call `OllamaServer.pick` and show an error flash if no server with relevant models is configured
- Rerun actions re-use the `ollama_server_id` and `llm_model` already stored on the original record
- `RewriteArticleJob` auto-chain prefers the same server's translate models; falls back to first available; skips silently if none configured (admin can trigger manually)
- `FetchFeedsJob` skips queueing rewrites if no servers are configured yet (no silent failures)

### Added — Multi-server / multi-model comparison
- **OllamaServer model** (`/admin/ollama_servers`) — admin can register multiple Ollama servers, each with independent lists of rewrite, translate, and refine models
- **Multi-target rewrite** — article show page has a collapsible "Run Rewrites on Targets" panel; each enabled server × model combo is a checkbox; submitting queues one `RewriteArticleJob` per selection (with `chain_translate: false` so the admin compares results before chaining)
- **Multi-target translate** — a parallel "Run Translations on Targets" panel lets the admin pick which completed rewrite to use and which server/model combos to translate on (`chain_autopost: false`); all results land on the same article page for side-by-side comparison
- **Server + model labels** on rewrite and translation cards — each card now shows the originating server name as a badge alongside the model name
- **Jobs accept `server_id:` and `model:` kwargs** (`RewriteArticleJob`, `TranslateArticleJob`, `RefineTranslationJob`) — existing single-target flows unchanged; `chain_translate`/`chain_autopost` flags control auto-chaining
- **Services accept `server:` and `model:`** (`ArticleRewriter`, `ArticleTranslator`, `TranslationRefiner`, `OllamaClient`) — all fall back to `OLLAMA_URL` env var when no server is supplied
- Fixed `TranslationRefiner#refine` — was referencing undefined `REFINE_MODEL` constant; now uses `REFINE_MODELS.first` via the `model:` kwarg
- **README rewrite** — full setup guide covering Ruby/Rails install, environment variables, database setup, Ollama installation and model pulls, background jobs, admin interface overview, and Docker/Kamal deployment
- Feed article count in feeds index is now a link that opens the articles list filtered by that feed
- **Double-click prevention** — global `turbo:submit-start` handler in the admin layout disables every submit button the moment its form is submitted (shows spinner); re-enables on Turbo error. Uses `cloneNode`/`appendChild` — no `innerHTML` — safe against XSS
- **Archive errors** — rewrites, translations, and articles now have an `archived` boolean. Error records show a 🗄 archive button; archived items are hidden from the default list views. Articles index has a "Show archived" checkbox filter. Archived articles can be unarchived from their show page



### Added — Version history and Persian text refinement
- Every rewrite and translation version is now stored and fully visible in the admin article view
- Active version is highlighted in green; all older versions remain accessible
- **"✓ Activate"** button on any rewrite or translation sets it as the preferred version for posting
- **"✦ Refine Persian"** button queues `RefineTranslationJob`, which runs the existing Persian text through `TranslationRefiner` (Qwen3 14B) to produce an improved Persian version stored as a new translation version
- New `TranslationRefiner` service with a Persian-specific editing system prompt
- `activate!` method on `Rewrite` and `Translation` deactivates all siblings for the same article, marking only one version as active at a time
- `AutopostJob` now only posts the **active** translation (not every completed one)
- `RewriteArticleJob` and `TranslateArticleJob` automatically activate each newly completed version
- Added `active` boolean column to `rewrites` and `translations` tables (default `false`)



### Added — Minitest suite
- 53 tests across models, services, jobs, and admin controllers
- Model tests: validations, uniqueness, scopes, `ignorable?`, `seed_bbc_feeds!` idempotency, `unposted_for` query
- Service tests: `BbcFeedFetcher` SSRF allowlist (scheme + host rejection), RSS parse + filter; `ArticleRewriter` `<think>` tag stripping; `TelegramPoster` message format
- Job tests: `FetchFeedsJob` enqueues `RewriteArticleJob` per new article, skips existing and disabled feeds
- Controller tests: HTTP Basic Auth required/rejected/accepted on all admin routes
- Added `webmock` + `minitest` gems to development/test group
- `config/initializers/required_env.rb` skips env-var check in test environment

### Added — Rails app conversion
- Full Rails 8 app with SQLite3, replacing the standalone `update.rb` script
- Six models: `Feed`, `Article`, `Rewrite`, `Translation`, `TelegramChannel`, `TelegramPost` with associations and status tracking
- Four services: `BbcFeedFetcher`, `OllamaClient`, `ArticleRewriter` (Qwen3 14B), `ArticleTranslator` (aya-expanse:32b), `TelegramPoster`
- Four background jobs via Solid Queue: `FetchFeedsJob`, `RewriteArticleJob`, `TranslateArticleJob`, `AutopostJob`
- Admin panel at `/admin` (HTTP Basic Auth) with Bootstrap 5.3.8 and Bootstrap Icons 1.13.1 (all CDN resources protected with SRI hashes)
- Admin sections: Dashboard, Feeds (enable/disable), Articles (filter, trigger rewrite/translate), Rewrites (edit + rerun), Translations (edit, manual post to any channel, rerun), Telegram Channels (CRUD, autopost toggle), Telegram Posts (history)
- Multiple Telegram channel support with per-channel autopost setting
- Solid Queue recurring tasks: fetch feeds every 30 min, autopost every 5 min
- `db/seeds.rb` seeds all 7 BBC RSS feeds automatically (`bin/rails db:seed`)
- `plan.md` documents full architecture



### Changed
- Added Qwen3 14B rewrite step before translation: each article body is rewritten/explained in plain English before being translated to Persian
- Extracted all logic into focused methods (`parse_feed_entries`, `skip_article?`, `rewrite_description`, `translate_and_post`, `post_to_telegram`, etc.) to satisfy RuboCop method/block length limits
- Promoted `db`, `bot`, `prompts` to instance variables for cleaner method signatures
- Extracted `multi_mode?` and `log_skip` helpers; fixed all `Layout/LineLength` and `Style/IfUnlessModifier` offenses
- Replaced `news-api` gem with `feedjira` + `httparty` for fetching BBC news directly from RSS feeds
- Added all seven BBC RSS feeds: top, world, uk, business, technology, science, health
- Extracted article fetching into `fetch_bbc_articles` method with per-feed error handling
- Removed `NEWS_API_KEY` requirement — no API key needed, feeds are public
- Articles are now deduplicated by URL across all feeds before processing
- Dropped image posting (BBC RSS feeds do not reliably include `urlToImage`); all messages sent as text
- Removed the `content == description` skip check (RSS entries have only `summary`)



### Changed
- Replaced OpenAI API with Ollama AI for local LLM inference
- Updated `update.rb` to use `ollama-ai` gem instead of `ruby-openai`
- Changed environment variable from `OPENAI_API_KEY` to `OLLAMA_URL` and `OLLAMA_MODEL`
- Updated API client initialization to use Ollama.new with local server address
- Modified chat completion call to use Ollama's chat method with compatible parameters
- Updated `.env.example` to include Ollama configuration variables
- Updated `readme.md` to reflect Ollama AI usage and setup instructions
- Updated `Dockerfile` to install `ollama-ai` gem instead of `httparty`
- Removed `OPENAI_API_KEY` from required environment variables (now using local Ollama)

### Fixed
- Added OpenSSL configuration to resolve "unable to get certificate CRL" SSL errors on macOS
- Configured certificate store to disable CRL checking for News API connections
