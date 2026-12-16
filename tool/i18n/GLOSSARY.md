# ChessDex translation glossary

Use these terms everywhere. Consistency matters more than variety.

## Audience and voice

- **zh_Hans**: mainland China conventions (Chinese Chess Association terms).
  Full-width punctuation (，。：；！？「」 not used; use “ ” for quotes).
- **zh_Hant**: Taiwan conventions (Traditional characters, Taiwan chess
  vocabulary, e.g. 主教/騎士/城堡). Full-width punctuation, 「 」 for quotes.
- **fr**: France. Tutoiement (« tu ») for the coaches and the app talking to
  the player, as chess apps and coaches usually do. Guillemets « » for
  quotes. Narrow no-break space U+202F before ! ? ; and no-break space
  U+00A0 before : and inside « ».
- **ru**: Russia. Informal «ты» from coaches and opponents; the app's own UI
  text (buttons, settings) is neutral imperative/infinitive style as in
  common Russian apps. «ёлочки» for quotes.
- **es**: Spain. Tuteo («tú») from the coaches, the opponents and the app
  talking to the player. Short button labels stay nouns or infinitives
  (Ajustes, Rendirse), the way Spanish apps label them. Opening question
  and exclamation marks (¿ ¡). No space before ! ? : ;. Comillas angulares
  « » without a space inside. Piece names have mixed gender, so a template
  uses «tu {piece}» (tu does not change) and never «el {piece}» or
  «la {piece}».
- Coaches and opponents have personalities (a gruff retired engineer, a
  bubbly ten-year-old, a smug teenager). Keep the voice, jokes and rhythm;
  rewrite idioms so they land in the target culture instead of translating
  word for word.
- Never use an ellipsis (… or ...). Never use the word for “concept”
  (概念, concept, концепция, concepto) for the app's objectives.
- Keep `{placeholders}` exactly, never translate their names. Phrase the
  sentence so placeholder values (piece names, noun phrases) can stay in
  their base form (Russian nominative; French and Spanish without a gendered
  article, e.g. prefer “le {piece}” only if every value is masculine, and in
  Spanish use “tu {piece}”; otherwise rephrase).
- Squares (e4), SAN moves (Nf3), numbers and ratings stay as written.
- Never tell the player “the best move”; the app never gives it.

## Chess terms

| English | zh_Hans | zh_Hant | fr | ru | es |
|---|---|---|---|---|---|
| king | 王 | 國王 | roi | король | rey |
| queen | 后 | 皇后 | dame | ферзь | dama |
| rook | 车 | 城堡 | tour | ладья | torre |
| bishop | 象 | 主教 | fou | слон | alfil |
| knight | 马 | 騎士 | cavalier | конь | caballo |
| pawn | 兵 | 士兵 | pion | пешка | peón |
| light-squared bishop | 白格象 | 白格主教 | fou de cases blanches | белопольный слон | alfil de casillas blancas |
| dark-squared bishop | 黑格象 | 黑格主教 | fou de cases noires | чернопольный слон | alfil de casillas negras |
| White / Black (sides) | 白方 / 黑方 | 白方 / 黑方 | les Blancs / les Noirs | белые / чёрные | las blancas / las negras |
| check | 将军 | 將軍 | échec | шах | jaque |
| checkmate | 将杀 | 將死 | échec et mat / mat | мат | jaque mate |
| stalemate | 逼和 | 逼和 | pat | пат | ahogado |
| draw | 和棋 | 和局 | nulle | ничья | tablas |
| resign | 认输 | 認輸 | abandonner | сдаться | rendirse |
| castle / castling | 王车易位 | 王車易位 | roquer / roque | рокировать / рокировка | enrocar / enroque |
| castle kingside | 短易位 | 短易位 | petit roque | короткая рокировка | enroque corto |
| castle queenside | 长易位 | 長易位 | grand roque | длинная рокировка | enroque largo |
| en passant | 吃过路兵 | 吃過路兵 | prise en passant | взятие на проходе | captura al paso |
| promotion | 升变 | 升變 | promotion | превращение | promoción |
| capture / take | 吃 / 吃掉 | 吃 / 吃掉 | prendre / prise | взять / взятие | capturar / captura |
| fork | 击双 | 雙重攻擊 | fourchette | вилка | horquilla |
| pin | 牵制 | 牽制 | clouage | связка | clavada |
| skewer | 串击 | 串擊 | enfilade | сквозной удар | enfilada |
| discovered attack | 闪击 | 閃擊 | attaque à la découverte | вскрытое нападение | ataque a la descubierta |
| double check | 双将 | 雙將 | échec double | двойной шах | jaque doble |
| hanging / loose piece | 悬子 / 没有保护的子 | 懸子 / 沒有保護的棋子 | pièce en prise / non protégée | висящая / незащищённая фигура | pieza colgada / indefensa |
| sacrifice | 弃子 | 棄子 | sacrifice | жертва | sacrificio |
| trade / exchange | 兑换 | 兌換 | échange | размен | cambio |
| the exchange (R for minor) | 得半子 / 换半子 | 得半子 / 換半子 | la qualité | качество | la calidad |
| tempo | 先手 / 一步棋 | 先手 / 一步棋 | temps | темп | tiempo |
| initiative | 主动权 | 主動權 | initiative | инициатива | iniciativa |
| development | 出子 | 出子 | développement | развитие | desarrollo |
| center | 中心 | 中心 | centre | центр | centro |
| open file | 开放线 | 開放線 | colonne ouverte | открытая линия | columna abierta |
| half-open file | 半开放线 | 半開放線 | colonne semi-ouverte | полуоткрытая линия | columna semiabierta |
| outpost | 前哨 | 前哨 | avant-poste | форпост | puesto avanzado |
| passed pawn | 通路兵 | 通路兵 | pion passé | проходная пешка | peón pasado |
| isolated pawn | 孤兵 | 孤兵 | pion isolé | изолированная пешка | peón aislado |
| doubled pawns | 叠兵 | 疊兵 | pions doublés | сдвоенные пешки | peones doblados |
| backward pawn | 落后兵 | 落後兵 | pion arriéré | отсталая пешка | peón retrasado |
| pawn structure | 兵形 | 兵形 | structure de pions | пешечная структура | estructura de peones |
| zugzwang | 无等着 | 無等著 | zugzwang | цугцванг | zugzwang |
| opening | 开局 | 開局 | ouverture | дебют | apertura |
| middlegame | 中局 | 中局 | milieu de partie | миттельшпиль | medio juego |
| endgame | 残局 | 殘局 | finale | эндшпиль | final |
| opening book | 开局库 | 開局庫 | livre d'ouvertures | дебютная книга | libro de aperturas |
| blunder | 漏着 | 漏著 | gaffe | зевок | error grave |
| mistake | 错着 | 錯著 | erreur | ошибка | error |
| inaccuracy | 疑问着 | 疑問著 | imprécision | неточность | imprecisión |
| brilliant move | 妙着 | 妙著 | coup brillant | блестящий ход | jugada brillante |
| move (one move) | 着 / 步 | 著 / 步 | coup | ход | jugada |
| turn (whose move) | 轮到 | 輪到 | trait | очередь хода | turno |
| attack / defend | 攻击 / 保护 | 攻擊 / 保護 | attaquer / défendre | атаковать / защищать | atacar / defender |
| threat | 威胁 | 威脅 | menace | угроза | amenaza |
| king safety | 王的安全 | 國王安全 | sécurité du roi | безопасность короля | seguridad del rey |
| material | 子力 | 子力 | matériel | материал | material |
| engine (Stockfish) | 引擎 | 引擎 | moteur | движок | motor |
| rating | 等级分 | 等級分 | classement Elo / Elo | рейтинг | Elo |
| time control | 用时 | 時間控制 | cadence | контроль времени | ritmo |
| premove | 预走 | 預走 | prémouvement | предход | premovimiento |
| arrow / highlight (board marks) | 箭头 / 标记 | 箭頭 / 標記 | flèche / surlignage | стрелка / выделение | flecha / resalte |

## App terms

| English | zh_Hans | zh_Hant | fr | ru | es |
|---|---|---|---|---|---|
| ChessDex (brand) | ChessDex | ChessDex | ChessDex | ChessDex | ChessDex |
| objective(s) | 目标 | 目標 | objectif(s) | цель / цели | objetivo(s) |
| task(s) | 任务 | 任務 | tâche(s) | задача / задачи | tarea(s) |
| Fundamentals | 基本功 | 基本功 | Fondamentaux | Основы | Fundamentos |
| Pressure | 施压 | 施壓 | Pression | Давление | Presión |
| Control | 控制 | 控制 | Contrôle | Контроль | Control |
| Counter | 反击 | 反擊 | Contre-jeu | Контригра | Contrajuego |
| coach | 教练 | 教練 | coach | тренер | entrenador |
| opponent | 对手 | 對手 | adversaire | соперник | rival |
| Practice (offline vs bots) | 练习 | 練習 | Entraînement | Тренировка | Práctica |
| Lobby | 大厅 | 大廳 | Salon | Лобби | Sala |
| Playback / replay | 回放 | 重播 | Revoir | Просмотр | Repetición |
| Database | 资料库 | 資料庫 | Base de données | База | Base de datos |
| Keywords | 关键词 | 關鍵詞 | Mots-clés | Ключевые слова | Palabras clave |
| Famous games | 名局 | 名局 | Parties célèbres | Знаменитые партии | Partidas célebres |
| review (post-game) | 复盘 | 覆盤 | analyse de partie | разбор партии | análisis |
| quick check | 快速检查 | 快速檢查 | vérification rapide | быстрая проверка | comprobación rápida |
| Is it safe? | 安全吗？ | 安全嗎？ | C'est sûr ? | Это безопасно? | ¿Es seguro? |
| Settings | 设置 | 設定 | Paramètres | Настройки | Ajustes |
| Update | 更新 | 更新 | Mise à jour | Обновление | Actualización |

## People

Transliterate famous players and authors the standard way for each
language (尼姆佐维奇 / 尼姆佐維奇 / Nimzowitsch / Нимцович / Nimzowitsch; 卡帕布兰卡 /
卡帕布蘭卡 / Capablanca / Капабланка / Capablanca; 塔尔 / 塔爾 / Tal / Таль / Tal; 斯坦尼茨 /
史坦尼茲 / Steinitz / Стейниц / Steinitz). App characters (coaches and practice
opponents) use exactly these names, in speech too:

| English | zh_Hans | zh_Hant | fr | ru | es |
|---|---|---|---|---|---|
| Mr. Lee | 李先生 | 李先生 | M. Lee | господин Ли | Sr. Lee |
| Mia | 米娅 | 米婭 | Mia | Миа | Mia |
| Leo | 里奥 | 里歐 | Léo | Лео | Leo |
| Priya | 普丽娅 | 普麗婭 | Priya | Прия | Priya |
| Viktor | 维克多 | 維克多 | Viktor | Виктор | Viktor |
| Dre | 德雷 | 德雷 | Dre | Дре | Dre |
| Karim | 卡里姆 | 卡里姆 | Karim | Карим | Karim |
| Coach Ruth | 露丝教练 | 露絲教練 | Coach Ruth | тренер Рут | Entrenadora Ruth |
| Ruth | 露丝 | 露絲 | Ruth | Рут | Ruth |
| GM Volkov | 沃尔科夫特级大师 | 沃爾科夫特級大師 | GMI Volkov | ГМ Волков | GM Volkov |
| Volkov | 沃尔科夫 | 沃爾科夫 | Volkov | Волков | Volkov |
| Tommy | 汤米 | 湯米 | Tommy | Томми | Tommy |
| Ellie | 艾莉 | 艾莉 | Ellie | Элли | Ellie |
| Kai | 凯 | 凱 | Kai | Кай | Kai |
| Noah | 诺亚 | 諾亞 | Noah | Ноа | Noah |
| Aisha | 艾莎 | 艾莎 | Aïcha | Аиша | Aisha |
| Jun | 阿俊 | 阿俊 | Jun | Джун | Jun |
| Bea | 碧雅 | 碧雅 | Béa | Беа | Bea |
| Ms. Okafor | 奥卡福老师 | 奧卡福老師 | Mme Okafor | госпожа Окафор | Sra. Okafor |
| Nadia | 娜迪亚 | 娜迪亞 | Nadia | Надя | Nadia |
| Marcus | 马库斯 | 馬可斯 | Marcus | Маркус | Marcus |
| Zeke | 齐克 | 齊克 | Zeke | Зик | Zeke |
| Big Tony | 大托尼 | 大東尼 | Gros Tony | Большой Тони | Tony el Grande |
| Mr. Hoffmann | 霍夫曼先生 | 霍夫曼先生 | M. Hoffmann | господин Хоффман | Sr. Hoffmann |
| Blitz Benny | 闪电本尼 | 閃電班尼 | Benny l'Éclair | Блиц-Бенни | Benny el Relámpago |
| Ingrid | 英格丽 | 英格麗 | Ingrid | Ингрид | Ingrid |
| The Professor | 教授 | 教授 | Le Professeur | Профессор | El Profesor |
| Lupe | 卢佩 | 盧佩 | Lupe | Лупе | Lupe |
| Rahul | 拉胡尔 | 拉胡爾 | Rahul | Рахул | Rahul |
| Tomasz | 托马什 | 托馬什 | Tomasz | Томаш | Tomasz |
| Mei Lin | 美琳 | 美琳 | Mei Lin | Мэй Линь | Mei Lin |
| FM Lucas | 棋联大师卢卡斯 | 棋聯大師盧卡斯 | MF Lucas | МФ Лукас | MF Lucas |
| IM Sofia | 国际大师索菲亚 | 國際大師索菲亞 | MI Sofia | ММ София | MI Sofía |
| GM Kofi | 特级大师科菲 | 特級大師科菲 | GMI Kofi | ГМ Кофи | GM Kofi |
| ROOK-E | ROOK-E | ROOK-E | ROOK-E | ROOK-E | ROOK-E |

Names without a title (e.g. Lucas, Sofia, Kofi, Okafor) follow the same
transliteration without the title. Spanish keeps the usual chess-book
spellings of famous players (Nimzowitsch, Capablanca, Tal, Steinitz).

## Opening names (es)

- Defense → Defensa. Families: siciliana, francesa, india de rey, india de
  dama, nimzoindia, eslava, semieslava, holandesa, escandinava, Caro-Kann,
  Alekhine, Petrov, Philidor, Benoni, Grünfeld.
- Ruy Lopez → Apertura española. English Opening → Apertura inglesa.
  Réti Opening → Apertura Réti. Italian Game → Apertura italiana.
  Scotch Game → Apertura escocesa. Four Knights Game → Apertura de los
  cuatro caballos. Queen's Pawn Game → Apertura de peón de dama.
- Gambit → Gambito (de dama, de rey). Accepted → aceptado. Declined →
  rechazado. Countergambit → Contragambito.
- Variation → Variante. Attack → Ataque. System → Sistema (an opening
  system, not an objective). Proper names stay (Najdorf, Zagreb).
