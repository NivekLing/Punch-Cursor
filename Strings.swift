import Foundation

/// Order of the columns in the table below.
enum Language: String, CaseIterable, Identifiable {
    case en, zhHant, zhHans, ja, ko, es, fr, de

    var id: String { rawValue }

    var nativeName: String {
        switch self {
        case .en: return "English"
        case .zhHant: return "繁體中文"
        case .zhHans: return "简体中文"
        case .ja: return "日本語"
        case .ko: return "한국어"
        case .es: return "Español"
        case .fr: return "Français"
        case .de: return "Deutsch"
        }
    }

    /// The Mac's own language, if we have it.
    static var system: Language {
        let code = Locale.preferredLanguages.first ?? "en"
        if code.hasPrefix("zh") {
            let traditional = code.contains("Hant") || code.contains("TW") || code.contains("HK") || code.contains("MO")
            return traditional ? .zhHant : .zhHans
        }
        return Language(rawValue: String(code.prefix(2))) ?? .en
    }

    func text(_ key: String) -> String {
        guard let row = strings[key], let column = Language.allCases.firstIndex(of: self) else { return key }
        return row[column]
    }
}

private let strings: [String: [String]] = [
    "tabCursor": ["Cursor", "游標", "光标", "カーソル", "커서", "Cursor", "Curseur", "Zeiger"],
    "tiny": ["XS", "特小", "特小", "特小", "아주 작게", "Mini", "Très petit", "Winzig"],
    "huge": ["XL", "特大", "特大", "特大", "아주 크게", "Enorme", "Très grand", "Riesig"],
    "pointer": ["Pointer style", "指標樣式", "指针样式", "ポインタの形", "포인터 모양", "Estilo del puntero", "Style du pointeur", "Zeigerstil"],
    "pointerSize": ["Pointer size", "指標大小", "指针大小", "ポインタの大きさ", "포인터 크기", "Tamaño del puntero", "Taille du pointeur", "Zeigergröße"],
    "ptr_system": ["macOS", "macOS", "macOS", "macOS", "macOS", "macOS", "macOS", "macOS"],
    "ptr_classic": ["Classic", "經典", "经典", "クラシック", "클래식", "Clásico", "Classique", "Klassisch"],
    "ptr_windows": ["Windows 11", "Windows 11", "Windows 11", "Windows 11", "Windows 11", "Windows 11", "Windows 11", "Windows 11"],
    "ptr_dot": ["Dot", "圓點", "圆点", "ドット", "점", "Punto", "Point", "Punkt"],
    "ptr_ring": ["Ring", "圓環", "圆环", "リング", "고리", "Anillo", "Anneau", "Ring"],
    "ptr_banana": ["Banana", "香蕉", "香蕉", "バナナ", "바나나", "Plátano", "Banane", "Banane"],
    "ptr_paw": ["Paw", "小手", "小手", "おてて", "손바닥", "Manita", "Patte", "Pfote"],
    "ptr_heart": ["Heart", "愛心", "爱心", "ハート", "하트", "Corazón", "Cœur", "Herz"],
    "behaviour": ["What Punch does", "Punch 的行動", "Punch 的行动", "パンチの動き", "펀치의 행동", "Qué hace Punch", "Comportement", "Verhalten"],
    "follow": ["Follow the pointer", "跟著游標", "跟着光标", "ポインタを追う", "포인터 따라가기", "Seguir el puntero", "Suivre le pointeur", "Dem Zeiger folgen"],
    "roam": ["Roam on his own", "自由活動", "自由活动", "自由に歩き回る", "자유롭게 돌아다니기", "Pasear solo", "Se promener seul", "Frei herumlaufen"],
    "autoBoth": ["Auto (both)", "自動（兩者）", "自动（两者）", "自動（両方）", "자동 (둘 다)", "Auto (ambos)", "Auto (les deux)", "Auto (beides)"],
    "wallpaperNote": ["Looks at your wallpaper picture to find ledges to climb. The picture never leaves your Mac. If macOS asks for access to your files, this is why. Some wallpapers can’t be used.", "查看你的桌布圖片，尋找可以攀爬的邊緣。圖片不會離開你的 Mac。如果 macOS 詢問是否允許取用檔案，就是為了這個功能。部分桌布無法使用。", "查看你的壁纸图片，寻找可以攀爬的边缘。图片不会离开你的 Mac。如果 macOS 询问是否允许访问文件，就是为了这个功能。部分壁纸无法使用。", "登れる場所を探すために壁紙の画像を読み込みます。画像が Mac の外に送られることはありません。macOS がファイルへのアクセスを確認した場合は、この機能のためです。使えない壁紙もあります。", "올라갈 곳을 찾기 위해 배경화면 사진을 읽습니다. 사진은 Mac 밖으로 전송되지 않습니다. macOS가 파일 접근을 요청하면 이 기능 때문입니다. 일부 배경화면은 사용할 수 없습니다.", "Mira la imagen de tu fondo de pantalla para encontrar salientes. La imagen no sale de tu Mac. Si macOS pide acceso a tus archivos, es por esto. Algunos fondos no se pueden usar.", "Regarde l’image de votre fond d’écran pour trouver des rebords. Elle ne quitte pas votre Mac. Si macOS demande l’accès à vos fichiers, c’est pour cela. Certains fonds ne sont pas utilisables.", "Liest dein Hintergrundbild, um Kanten zum Klettern zu finden. Das Bild verlässt deinen Mac nicht. Wenn macOS nach Zugriff auf Dateien fragt, ist das der Grund. Manche Hintergründe gehen nicht."],
    "wallpaper": ["Climb on the wallpaper", "在桌布上攀爬", "在壁纸上攀爬", "壁紙によじ登る", "배경화면 오르기", "Trepar por el fondo", "Grimper sur le fond d’écran", "Am Hintergrundbild klettern"],
    "feed": ["Feed Punch", "餵 Punch", "喂 Punch", "パンチにおやつ", "펀치에게 간식", "Dar de comer", "Nourrir Punch", "Punch füttern"],
    "bucket": ["Snack bucket on screen", "螢幕上的點心桶", "屏幕上的零食桶", "おやつバケツを置く", "간식 바구니 표시", "Cubo de premios", "Seau de friandises", "Snack-Eimer anzeigen"],
    "apple": ["Apple", "蘋果", "苹果", "りんご", "사과", "Manzana", "Pomme", "Apfel"],
    "banana": ["Banana", "香蕉", "香蕉", "バナナ", "바나나", "Plátano", "Banane", "Banane"],
    "potato": ["Sweet potato", "番薯", "红薯", "さつまいも", "고구마", "Boniato", "Patate douce", "Süßkartoffel"],
    "carrot": ["Carrot", "紅蘿蔔", "胡萝卜", "にんじん", "당근", "Zanahoria", "Carotte", "Karotte"],
    "cabbage": ["Cabbage", "高麗菜", "卷心菜", "キャベツ", "양배추", "Repollo", "Chou", "Kohl"],
    "gravity": ["Gravity (stays on the bottom and ledges)", "重力模式（只在底部和邊緣上）", "重力模式（只在底部和边缘上）", "重力モード（下と足場の上だけ）", "중력 모드 (바닥과 턱 위에서만)", "Gravedad (abajo y en bordes)", "Gravité (en bas et sur les rebords)", "Schwerkraft (unten und auf Kanten)"],
    "appearance": ["Appearance", "外觀", "外观", "外観", "화면 모드", "Apariencia", "Apparence", "Erscheinungsbild"],
    "look_system": ["Match Mac", "跟隨系統", "跟随系统", "システム", "시스템", "Sistema", "Système", "System"],
    "look_light": ["Light", "淺色", "浅色", "ライト", "라이트", "Claro", "Clair", "Hell"],
    "look_dark": ["Dark", "深色", "深色", "ダーク", "다크", "Oscuro", "Sombre", "Dunkel"],
    "open": ["Open Punch Cursor…", "打開 Punch Cursor…", "打开 Punch Cursor…", "Punch Cursor を開く…", "Punch Cursor 열기…", "Abrir Punch Cursor…", "Ouvrir Punch Cursor…", "Punch Cursor öffnen…"],
    "pause": ["Pause (show normal cursor)", "暫停（顯示一般游標）", "暂停（显示普通光标）", "一時停止（通常のカーソルを表示）", "일시 정지 (기본 커서 표시)", "Pausar (mostrar cursor normal)", "Pause (curseur normal)", "Pause (normaler Zeiger)"],
    "about": ["About Punch Cursor", "關於 Punch Cursor", "关于 Punch Cursor", "Punch Cursor について", "Punch Cursor 정보", "Acerca de Punch Cursor", "À propos de Punch Cursor", "Über Punch Cursor"],
    "quit": ["Quit Punch Cursor", "結束 Punch Cursor", "退出 Punch Cursor", "Punch Cursor を終了", "Punch Cursor 종료", "Salir de Punch Cursor", "Quitter Punch Cursor", "Punch Cursor beenden"],
    "tabGuide": ["Punch", "Punch", "Punch", "パンチ", "펀치", "Punch", "Punch", "Punch"],
    "tabSettings": ["Settings", "設定", "设置", "設定", "설정", "Ajustes", "Réglages", "Einstellungen"],
    "tabAbout": ["About", "關於", "关于", "情報", "정보", "Acerca de", "À propos", "Info"],
    "language": ["Language", "語言", "语言", "言語", "언어", "Idioma", "Langue", "Sprache"],
    "toy": ["Orange stuffed toy", "橘色猩猩玩偶", "橙色猩猩玩偶", "オランウータンのぬいぐるみ", "오랑우탄 인형", "Peluche naranja", "Peluche orange", "Oranges Kuscheltier"],
    "toyOn": ["On", "開啟", "开启", "オン", "켬", "Activado", "Activé", "Ein"],
    "toyAuto": ["Auto", "自動", "自动", "自動", "자동", "Auto", "Auto", "Auto"],
    "toyOff": ["Off", "關閉", "关闭", "オフ", "끔", "Desactivado", "Désactivé", "Aus"],
    "size": ["Size", "大小", "大小", "サイズ", "크기", "Tamaño", "Taille", "Größe"],
    "small": ["Small", "小", "小", "小", "작게", "Pequeño", "Petit", "Klein"],
    "medium": ["Medium", "中", "中", "中", "보통", "Mediano", "Moyen", "Mittel"],
    "large": ["Large", "大", "大", "大", "크게", "Grande", "Grand", "Groß"],
    "outOfWay": ["Move out of my way (menus, reading)", "不要擋住我（選單、閱讀時）", "不要挡住我（菜单、阅读时）", "邪魔にならない（メニュー・閲覧中）", "방해하지 않기 (메뉴, 읽는 중)", "No estorbar (menús y lectura)", "Ne pas gêner (menus, lecture)", "Nicht im Weg sein (Menüs, Lesen)"],
    "sounds": ["Click sounds", "點按音效", "点击音效", "クリック音", "클릭 소리", "Sonido al hacer clic", "Son au clic", "Klickgeräusche"],
    "startup": ["Start when my Mac starts", "開機時自動啟動", "开机时自动启动", "Mac の起動時に開く", "Mac 시작 시 실행", "Abrir al iniciar el Mac", "Lancer au démarrage du Mac", "Beim Mac-Start öffnen"],
    "loginItems": ["Open Login Items settings", "打開「登入項目」設定", "打开“登录项”设置", "ログイン項目の設定を開く", "로그인 항목 설정 열기", "Abrir ítems de inicio", "Ouvrir les éléments d’ouverture", "Anmeldeobjekte öffnen"],
    "approve": ["Allow Punch Cursor in Login Items to finish.", "請在「登入項目」中允許 Punch Cursor。", "请在“登录项”中允许 Punch Cursor。", "ログイン項目で Punch Cursor を許可してください。", "로그인 항목에서 Punch Cursor를 허용하세요.", "Permite Punch Cursor en los ítems de inicio.", "Autorisez Punch Cursor dans les éléments d’ouverture.", "Erlaube Punch Cursor in den Anmeldeobjekten."],
    "startupFailed": ["Could not change this. Move the app to Applications and try again.", "無法更改。請將 App 移到「應用程式」後再試。", "无法更改。请将 App 移到“应用程序”后重试。", "変更できません。アプリを「アプリケーション」に移して再度お試しください。", "변경할 수 없습니다. 앱을 응용 프로그램으로 옮긴 후 다시 시도하세요.", "No se pudo cambiar. Mueve la app a Aplicaciones e inténtalo de nuevo.", "Modification impossible. Placez l’app dans Applications et réessayez.", "Änderung nicht möglich. Verschiebe die App nach „Programme“."],
    "autoCheck": ["Check for updates when Punch Cursor opens", "開啟 Punch Cursor 時檢查更新", "打开 Punch Cursor 时检查更新", "起動時にアップデートを確認", "Punch Cursor를 열 때 업데이트 확인", "Buscar actualizaciones al abrir Punch Cursor", "Rechercher les mises à jour à l’ouverture", "Beim Öffnen nach Updates suchen"],
    "viewUpdate": ["View Update", "查看更新", "查看更新", "アップデートを見る", "업데이트 보기", "Ver actualización", "Voir la mise à jour", "Update ansehen"],
    "updateTitle": ["A new version is ready. Update now?", "有新版本可以使用，要現在更新嗎？", "有新版本可以使用，要现在更新吗？", "新しいバージョンがあります。今すぐ更新しますか？", "새 버전이 있습니다. 지금 업데이트할까요?", "Hay una versión nueva. ¿Actualizar ahora?", "Une nouvelle version est prête. Mettre à jour ?", "Eine neue Version ist da. Jetzt aktualisieren?"],
    "youHave": ["You have version", "目前版本", "当前版本", "現在のバージョン", "현재 버전", "Tienes la versión", "Version actuelle :", "Deine Version:"],
    "whatsNew": ["What’s new", "更新內容", "更新内容", "新機能", "새로운 기능", "Novedades", "Nouveautés", "Neuigkeiten"],
    "later": ["Later", "稍後", "稍后", "あとで", "나중에", "Más tarde", "Plus tard", "Später"],
    "affection": ["Affection", "好感度", "好感度", "なつき度", "호감도", "Cariño", "Affection", "Zuneigung"],
    "happiness": ["Mood", "心情", "心情", "きげん", "기분", "Ánimo", "Humeur", "Laune"],
    "fullness": ["Fullness", "飽食度", "饱食度", "まんぷく度", "포만감", "Saciedad", "Satiété", "Sättigung"],
    "feeling_angry": ["Hmph! Punch is cross.", "哼！Punch 生氣了。", "哼！Punch 生气了。", "ぷんぷん！パンチは怒っています。", "흥! 펀치가 화났어요.", "¡Hmf! Punch está enfadado.", "Pff ! Punch est fâché.", "Hmpf! Punch ist sauer."],
    "feeling_starving": ["So hungry he can’t move…", "餓到走不動了……", "饿到走不动了……", "おなかがすいて動けない…", "배고파서 움직일 수가 없어요…", "Tiene tanta hambre que no se mueve…", "Trop faim pour bouger…", "Zu hungrig, um sich zu bewegen…"],
    "feeling_hungry": ["Punch is hungry.", "Punch 肚子餓了。", "Punch 肚子饿了。", "パンチはおなかがすいています。", "펀치가 배고파요.", "Punch tiene hambre.", "Punch a faim.", "Punch hat Hunger."],
    "feeling_loving": ["Punch adores you!", "Punch 最喜歡你了！", "Punch 最喜欢你了！", "パンチはあなたが大好き！", "펀치는 당신이 정말 좋아요!", "¡Punch te adora!", "Punch vous adore !", "Punch hat dich lieb!"],
    "feeling_happy": ["Punch is in high spirits!", "Punch 心情超好！", "Punch 心情超好！", "パンチはごきげん！", "펀치는 신이 났어요!", "¡Punch está muy contento!", "Punch est tout joyeux !", "Punch ist bestens gelaunt!"],
    "feeling_calm": ["Punch is doing fine.", "Punch 很好。", "Punch 很好。", "パンチは元気です。", "펀치는 잘 지내요.", "Punch está bien.", "Punch va bien.", "Punch geht es gut."],
    "holidayToggle": ["Holiday surprise", "節日驚喜", "节日惊喜", "季節のサプライズ", "기념일 깜짝 선물", "Sorpresa festiva", "Surprise de fête", "Feiertags-Überraschung"],
    "holiday_newYear": ["New Year", "新年", "新年", "お正月", "새해", "Año Nuevo", "Nouvel An", "Neujahr"],
    "holiday_lunar": ["Lunar New Year", "農曆新年", "农历新年", "旧正月", "설날", "Año Nuevo Lunar", "Nouvel An lunaire", "Mondneujahr"],
    "holiday_halloween": ["Halloween", "萬聖節", "万圣节", "ハロウィン", "핼러윈", "Halloween", "Halloween", "Halloween"],
    "holiday_christmas": ["Christmas", "聖誕節", "圣诞节", "クリスマス", "크리스마스", "Navidad", "Noël", "Weihnachten"],
    "checkUpdate": ["Check for Updates", "檢查更新", "检查更新", "アップデートを確認", "업데이트 확인", "Buscar actualizaciones", "Rechercher des mises à jour", "Nach Updates suchen"],
    "checking": ["Checking…", "檢查中…", "检查中…", "確認中…", "확인 중…", "Buscando…", "Recherche…", "Suche läuft…"],
    "upToDate": ["You have the latest version.", "目前已是最新版本。", "当前已是最新版本。", "最新バージョンです。", "최신 버전입니다.", "Tienes la última versión.", "Vous avez la dernière version.", "Du hast die neueste Version."],
    "updateAvailable": ["New version:", "有新版本：", "有新版本：", "新しいバージョン：", "새 버전:", "Nueva versión:", "Nouvelle version :", "Neue Version:"],
    "updateNow": ["Update", "更新", "更新", "アップデート", "업데이트", "Actualizar", "Mettre à jour", "Aktualisieren"],
    "updating": ["Downloading…", "下載中…", "下载中…", "ダウンロード中…", "다운로드 중…", "Descargando…", "Téléchargement…", "Wird geladen…"],
    "updateFailed": ["Could not update. Try again later.", "無法更新，請稍後再試。", "无法更新，请稍后再试。", "更新できませんでした。後でもう一度お試しください。", "업데이트할 수 없습니다. 나중에 다시 시도하세요.", "No se pudo actualizar. Inténtalo más tarde.", "Mise à jour impossible. Réessayez plus tard.", "Update nicht möglich. Versuche es später erneut."],
    "noRelease": ["No release published yet.", "尚未發佈任何版本。", "尚未发布任何版本。", "公開されたバージョンはまだありません。", "아직 게시된 버전이 없습니다.", "Aún no hay ninguna versión publicada.", "Aucune version publiée pour l’instant.", "Noch keine Version veröffentlicht."],
    "style": ["Style", "風格", "风格", "スタイル", "스타일", "Estilo", "Style", "Stil"],
    "realistic": ["Realistic", "寫實", "写实", "リアル", "사실적", "Realista", "Réaliste", "Realistisch"],
    "cute": ["Cute", "可愛", "可爱", "かわいい", "귀엽게", "Tierno", "Mignon", "Niedlich"],
    "memorial": [
        "This app is made in memory of Punch, the little monkey we all loved. Though we have lost him, he still lives on with us. We hope you enjoy this little companion while you use your laptop.",
        "這個 App 是為了紀念我們深愛的小猴子 Punch 而做的。雖然我們失去了他，但他依然活在我們身邊。希望大家在使用電腦時，能享受這位小夥伴的陪伴。",
        "这个 App 是为了缅怀我们深爱的小猴子 Punch 而做的。虽然我们失去了他，但他依然活在我们身边。希望大家在使用笔记本电脑时，能享受这位小伙伴的陪伴。",
        "このアプリは、みんなに愛された小さなサル、パンチをしのんで作りました。彼はいなくなってしまいましたが、今も私たちと共に生きています。パソコンを使うひとときを、この小さな相棒と楽しんでください。",
        "이 앱은 우리가 사랑한 작은 원숭이 펀치를 기리며 만들었습니다. 우리 곁을 떠났지만 여전히 우리와 함께 살아 있습니다. 노트북을 쓰는 동안 이 작은 친구와 즐거운 시간 보내세요.",
        "Esta app está hecha en memoria de Punch, el monito al que tanto quisimos. Aunque lo hemos perdido, sigue viviendo con nosotros. Esperamos que disfrutes de este pequeño compañero mientras usas tu portátil.",
        "Cette application est dédiée à la mémoire de Punch, le petit singe que nous avons tant aimé. Même si nous l’avons perdu, il vit toujours avec nous. Profitez de ce petit compagnon pendant que vous utilisez votre ordinateur.",
        "Diese App erinnert an Punch, den kleinen Affen, den wir alle liebten. Auch wenn wir ihn verloren haben, lebt er bei uns weiter. Viel Freude mit diesem kleinen Begleiter an deinem Laptop.",
    ],
    "version": ["Version", "版本", "版本", "バージョン", "버전", "Versión", "Version", "Version"],
    "author": ["Author", "作者", "作者", "作者", "만든 사람", "Autor", "Auteur", "Autor"],
    "personal": ["A personal fan project inspired by Punch of Ichikawa City Zoo.", "以市川市動植物園的 Punch 為靈感的個人粉絲作品。", "以市川市动植物园的 Punch 为灵感的个人粉丝作品。", "市川市動植物園のパンチをモデルにした個人のファン作品です。", "이치카와시 동식물원의 펀치에서 영감을 받은 개인 팬 작품입니다.", "Proyecto personal inspirado en Punch, del zoo de Ichikawa.", "Projet personnel inspiré de Punch, du zoo d’Ichikawa.", "Privates Fanprojekt, inspiriert von Punch aus dem Zoo Ichikawa."],
]
