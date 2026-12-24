# Hifz & Fahm

## v2.29.1
- Fixes the crash on opening by removing speech and handwriting recognition for now

## v2.29.0
- Arabic speech and handwriting practice
- Writing box no longer scrolls the page
- Each Arabic Foundations lesson has its own questions
- Reading stages keep your earlier progress

## v2.28.0
- Added Arabic speech-to-text practice using the device's installed Arabic speech service.
- Added on-device ML Kit digital-ink handwriting recognition with Arabic model download.
- Added text-match feedback for speech and handwriting; neither feature grades accent, Tajweed, makharij or calligraphy quality.
- Raised Android minimum SDK to 24 and compile SDK to 36 for digital-ink recognition.

## v2.27.0
- Arabic: reading stages, finger tracing, listening test, weak words, streaks

## v2.26.0
- Arabic daily conversation vocabulary

## v2.25.0
- Arabic vocabulary by topic

## v2.24.0
- Arabic: guided lessons with word audio, teach then test
- Roots and grammar layout fixes

## v2.23.1
- Understand: choose the meaning and get it marked

## v2.23.0
- Quizzes mark your answer right or wrong
- Fixed overlapping Arabic letters and Words in context

## v2.22.0
- Arabic: roots, grammar lessons, understand ayahs

## v2.21.0
- Arabic: joining lesson and word-building game

## v2.20.0
- Learn Arabic module: letters, common words, words in context

## v2.19.0
- Word highlighting and exact timing for some reciters
- Printed-line Mushaf, surah switcher
- Search inside duas, add your own

## v2.18.0
- Slower, closer auto-scroll estimate; tap an ayah to sync it

## v2.17.0
- Dua categories with search and favourites
- Reciter grid with many more reciters
- Tajweed colours and ayah jump on the reading screen

## v2.16.0
- Reading screen follows the audio even without exact timing
- Follow audio button after manual scrolling
- Simpler home page; app split into modules

## v2.15.0
- Mushaf page view (604 pages) with optional tajweed colours
- Daily reading goal
- Five more reciters (12 in total)

## v2.14.0
- Read along while listening: Arabic, transliteration, English or Kiswahili, ayah highlighting
- Modern, Paper and Dark reading themes; playback speed
- Duas from the Quran by category

## v2.13.0
- Quran screen plays one continuous recording per surah (mp3quran.net), with pause and seek
- Download the whole Quran again for the new recordings

## v2.12.0
- Quran screen: ayahs now play back to back without loading pauses

## v2.11.0
- Quran screen (headphones icon): listen to any surah
- Choose from 7 reciters
- Download the whole Quran audio for offline listening
- Auto next in Learn and on the Quran screen

## v2.10.0
- Accounts (email and password)
- Classes: teachers share a code, students join
- Send a recording to your teacher and get written feedback
- Setup: in Supabase, Authentication > Sign In / Providers > Email, turn off "Confirm email"

## v2.9.0
- Word-by-word meanings from Quran Foundation, through Supabase

## v2.8.0
- Optional daily reminder (Settings)

## v2.7.0
- Download a surah’s audio for offline listening
- Meaning quiz

## v2.6.0
- Repeat a range of ayahs, with speed control
- Progress page, backup and restore
- Swahili translation (Al-Barwani)

## v2.5.0
- Optional English transliteration (Settings)

## v2.4.1
- Fix build error in Arabic text style

## v2.4.0
- Record a whole surah, keep and export recordings
- Word check of a recording (Groq Whisper, your own key)

## v2.3.0
- Home tab with daily goal, streak and shortcuts
- Settings tab
- Bismillah shown above ayah 1

## v2.2.0
- All 114 surahs and ayah picker
- Amiri Quran font (OFL)
- Al-Mukhtasar English tafsir, via spa5k/tafsir_api

## v2.0.0
- Android app
- Record yourself and play it back
- Update button when a new release is out


## Learn Arabic improvements (V2.27.0 update package)
- Added an Arabic Foundations course covering letter forms, short and long vowels, sukoon, shadda, tanween, hamza, sun/moon letters, beginner sentences and a short passage.
- Added a guided skills page for speaking, listening, reading comprehension and writing practice, including clear notes about handwriting assessment limits.
- Added Fatha, Kasra and Damma before the existing reading stages.
- Expanded everyday vocabulary topics and added grammar lessons for pronouns, gender, dual/plural, demonstratives, adjectives, sentence types, questions and negation.
- Existing Quran learning features and project version/build settings are retained.


## V2.28.0 feature status and limitations
- Speech recognition is integrated through the phone's speech-recognition service. Arabic availability and accuracy depend on the device and installed language packs; it compares recognised text with the target.
- Handwriting recognition is integrated through ML Kit Digital Ink Recognition. The Arabic model must be downloaded once before first use. It recognises text candidates, not handwriting beauty or calligraphic quality.
- A bundled native-speaker Arabic recording library is not included in this ZIP. Existing Quran reciter audio remains available in Quran lessons/listening activities; device speech services are not presented as native-speaker recordings.
- Existing Harakat, long-vowel, Sukoon, Shadda, Tanween, Hamza, sun/moon-letter, vocabulary and grammar lessons are retained. This release does not claim that every advanced grammar or graded-reading gap is fully covered.
