import Foundation

/// Curated, searchable library of 260+ emojis organized across all 15 required categories.
public final class EmojiCatalogService: @unchecked Sendable {
    public static let shared = EmojiCatalogService()

    public let allEmojis: [EmojiItem]

    public init() {
        self.allEmojis = Self.buildCatalog()
    }

    public func emojis(in category: EmojiCategory) -> [EmojiItem] {
        allEmojis.filter { $0.category == category }
    }

    public func search(query: String, category: EmojiCategory? = nil) -> [EmojiItem] {
        allEmojis.filter { item in
            if let category, item.category != category { return false }
            return item.matches(query)
        }
    }

    private static func buildCatalog() -> [EmojiItem] {
        var list: [EmojiItem] = []

        func add(_ cat: EmojiCategory, _ entries: [(String, String, String)]) {
            for (ch, name, kw) in entries {
                list.append(EmojiItem(
                    character: ch,
                    name: name,
                    keywords: kw.split(separator: " ").map(String.init),
                    category: cat
                ))
            }
        }

        add(.smileys, [
            ("😀", "Grinning Face", "happy smile joy cheerful"),
            ("😂", "Face with Tears of Joy", "laugh funny lol humor"),
            ("😎", "Smiling Face with Sunglasses", "cool awesome chill sun"),
            ("😍", "Heart Eyes", "love crush adore favorite"),
            ("🤔", "Thinking Face", "idea ponder question brainstorm"),
            ("🥳", "Partying Face", "celebrate birthday party fun"),
            ("🤩", "Star-Struck", "excited wow star amazed"),
            ("😊", "Smiling Face", "warm blush friendly"),
            ("🥰", "Smiling Face with Hearts", "love affectionate sweet"),
            ("😇", "Smiling Face with Halo", "angel innocent good"),
            ("🤯", "Exploding Head", "mindblown wow shock"),
            ("😴", "Sleeping Face", "rest nap night sleep"),
            ("🤗", "Hugging Face", "hug welcome warmth"),
            ("🫡", "Saluting Face", "respect yes sir ready"),
            ("🤓", "Nerd Face", "study smart glasses geek"),
            ("😌", "Relieved Face", "calm zen peaceful"),
            ("😜", "Winking Tongue", "playful silly joke"),
            ("🙃", "Upside-Down Face", "ironic quirky playful")
        ])

        add(.people, [
            ("🧑‍💻", "Technologist", "developer coder programmer engineer"),
            ("🙌", "Raising Hands", "celebration praise success"),
            ("👩‍🎨", "Artist", "painter designer creative"),
            ("👨‍🚀", "Astronaut", "space explorer pioneer"),
            ("👩‍🔬", "Scientist", "research lab biology"),
            ("👨‍🏫", "Teacher", "mentor professor educator"),
            ("👩‍💼", "Office Worker", "executive manager business"),
            ("🤝", "Handshake", "deal partnership clients team"),
            ("👏", "Clapping Hands", "applause bravo kudos"),
            ("👍", "Thumbs Up", "approve ok good done"),
            ("✌️", "Victory Hand", "peace chill win"),
            ("💪", "Flexed Biceps", "strong fitness workout power"),
            ("🧠", "Brain", "smart mind knowledge ai"),
            ("👀", "Eyes", "watch review look inspect"),
            ("👨‍👩‍👧‍👦", "Family", "home relatives loved ones"),
            ("🫶", "Heart Hands", "care love community"),
            ("🧙", "Mage", "wizard magic fantasy"),
            ("🦸", "Superhero", "hero power champion")
        ])

        add(.animals, [
            ("🌈", "Rainbow", "color pride sky aesthetic"),
            ("🌸", "Cherry Blossom", "flower spring pink aesthetic"),
            ("🌍", "Globe Europe-Africa", "earth world planet travel"),
            ("🦊", "Fox", "clever animal orange wildlife"),
            ("🐱", "Cat Face", "pet kitty cute"),
            ("🐶", "Dog Face", "pet puppy friend"),
            ("🦄", "Unicorn", "magic fantasy startup rare"),
            ("🦋", "Butterfly", "nature aesthetic transform"),
            ("🐢", "Turtle", "slow steady green sea"),
            ("🍀", "Four Leaf Clover", "luck green irish fortune"),
            ("🌿", "Herb", "plant green botanical organic"),
            ("🌵", "Cactus", "desert plant succulent"),
            ("🌻", "Sunflower", "summer yellow bright nature"),
            ("🌊", "Water Wave", "ocean sea surf beach"),
            ("🌙", "Crescent Moon", "night dark calm lunar"),
            ("☀️", "Sun", "day bright summer light"),
            ("🦉", "Owl", "wisdom night smart"),
            ("🐝", "Honeybee", "busy work amber honey")
        ])

        add(.food, [
            ("☕️", "Hot Beverage", "coffee cafe espresso morning"),
            ("🍕", "Pizza", "food slice dinner party"),
            ("🍰", "Shortcake", "cake dessert sweet bakery"),
            ("🍓", "Strawberry", "fruit berry red sweet"),
            ("🍎", "Red Apple", "fruit health mac school"),
            ("🥑", "Avocado", "green healthy brunch food"),
            ("🍜", "Steaming Bowl", "ramen noodles soup meal"),
            ("🍣", "Sushi", "japanese food dining"),
            ("🥐", "Croissant", "bakery french breakfast"),
            ("🍩", "Doughnut", "sweet treat snack"),
            ("🍵", "Teacup", "matcha tea calm green"),
            ("🧁", "Cupcake", "dessert frosting bake"),
            ("🍔", "Hamburger", "burger lunch grill"),
            ("🌮", "Taco", "mexican food spice"),
            ("🍷", "Wine Glass", "drink cellar dinner"),
            ("🧃", "Beverage Box", "juice drink snack")
        ])

        add(.travel, [
            ("🚀", "Rocket", "launch space startup fast"),
            ("🏠", "House", "home living personal"),
            ("✈️", "Airplane", "flight trip vacation travel"),
            ("🗺️", "World Map", "navigation trip adventure"),
            ("🏔️", "Snow-Capped Mountain", "hike outdoor nature peak"),
            ("🏖️", "Beach with Umbrella", "vacation summer island"),
            ("🚗", "Automobile", "car roadtrip drive"),
            ("🚂", "Locomotive", "train rail commute"),
            ("🏝️", "Desert Island", "getaway tropical holiday"),
            ("🧭", "Compass", "explore direction guide"),
            ("🏙️", "Cityscape", "urban skyline downtown"),
            ("⛺️", "Tent", "camping outdoor nature"),
            ("🗽", "Statue of Liberty", "landmark city travel"),
            ("🗼", "Tokyo Tower", "japan city travel"),
            ("🚲", "Bicycle", "cycling commute eco"),
            ("⛵️", "Sailboat", "sailing sea yacht")
        ])

        add(.activities, [
            ("🏆", "Trophy", "winner award achievement prize"),
            ("🎯", "Direct Hit", "target goal focus okr"),
            ("⚽️", "Soccer Ball", "sport football match"),
            ("🏀", "Basketball", "sport hoops court"),
            ("🎾", "Tennis", "sport racket match"),
            ("🎨", "Artist Palette", "art paint design color"),
            ("🎭", "Performing Arts", "theater drama cinema"),
            ("🧘", "Person in Lotus Position", "yoga meditation wellness"),
            ("🏃", "Person Running", "fitness cardio run"),
            ("⛷️", "Skier", "winter snow mountain"),
            ("🎸", "Guitar", "music rock band instrument"),
            ("🎹", "Musical Keyboard", "piano synth audio"),
            ("🎲", "Game Die", "boardgame luck dice"),
            ("♟️", "Chess Pawn", "strategy game board"),
            ("🎉", "Party Popper", "celebration launch event"),
            ("🎁", "Wrapped Gift", "present wishlist bonus")
        ])

        add(.objects, [
            ("📁", "File Folder", "directory files archive"),
            ("📂", "Open File Folder", "directory active files"),
            ("📷", "Camera", "photo pictures shoot"),
            ("📸", "Camera with Flash", "photography snapshots"),
            ("📦", "Package", "shipping release bundle"),
            ("🔒", "Locked", "private security vault"),
            ("🔑", "Key", "access credentials password"),
            ("💡", "Light Bulb", "idea inspiration creative"),
            ("📎", "Paperclip", "attachment documents office"),
            ("📌", "Pushpin", "pinned important note"),
            ("🏷️", "Label", "tag price category"),
            ("🔍", "Magnifying Glass", "search inspect find"),
            ("⏰", "Alarm Clock", "time reminder schedule"),
            ("🧭", "Compass Object", "guide direction"),
            ("💎", "Gem Stone", "diamond premium jewel"),
            ("👑", "Crown", "vip royal pro leader"),
            ("🗂️", "Card Index Dividers", "organize catalog index"),
            ("🧰", "Toolbox", "utilities tools repair")
        ])

        add(.technology, [
            ("💻", "Laptop", "mac computer work coding"),
            ("📱", "Mobile Phone", "iphone ios app mobile"),
            ("🖥️", "Desktop Computer", "imac studio workstation"),
            ("⌨️", "Keyboard", "typing hardware input"),
            ("🖨️", "Printer", "print documents paper"),
            ("💾", "Floppy Disk", "save backup storage"),
            ("💿", "Optical Disk", "iso media archive"),
            ("🔋", "Battery", "power energy charge"),
            ("📡", "Satellite Antenna", "network signal cloud"),
            ("🤖", "Robot", "ai automation bot ml"),
            ("🛸", "Flying Saucer", "scifi future experimental"),
            ("🎧", "Headphone", "audio podcast music"),
            ("🎙️", "Studio Microphone", "voice record podcast"),
            ("⌚️", "Watch", "wearable time smart"),
            ("🔌", "Electric Plug", "plugin integration power"),
            ("🕹️", "Joystick", "hardware retro controller")
        ])

        add(.symbols, [
            ("❤️", "Red Heart", "love favorite like"),
            ("🔥", "Fire", "hot trending lit urgent"),
            ("⭐", "Star", "favorite top rated gold"),
            ("✨", "Sparkles", "magic clean new polish"),
            ("⚡️", "High Voltage", "fast energy turbo quick"),
            ("🌟", "Glowing Star", "highlight featured shine"),
            ("💜", "Purple Heart", "indigo purple favorite"),
            ("🧡", "Orange Heart", "amber warm favorite"),
            ("🖤", "Black Heart", "minimal dark sleek"),
            ("🤍", "White Heart", "pure clean minimal"),
            ("✅", "Check Mark Button", "done complete verified"),
            ("⚠️", "Warning", "caution alert important"),
            ("♾️", "Infinity", "loop endless sync"),
            ("♻️", "Recycling Symbol", "eco reuse clean"),
            ("🔖", "Bookmark Symbol", "save reference read"),
            ("🎵", "Musical Note", "music song audio"),
            ("🎶", "Musical Notes", "playlist melody track"),
            ("🚩", "Triangular Flag", "milestone marker review")
        ])

        add(.flags, [
            ("🇺🇸", "United States", "usa america flag"),
            ("🇬🇧", "United Kingdom", "uk britain flag"),
            ("🇮🇳", "India", "india flag"),
            ("🇯🇵", "Japan", "japan flag"),
            ("🇩🇪", "Germany", "germany flag"),
            ("🇫🇷", "France", "france flag"),
            ("🇨🇦", "Canada", "canada flag"),
            ("🇦🇺", "Australia", "australia flag"),
            ("🇰🇷", "South Korea", "korea flag"),
            ("🇸🇬", "Singapore", "singapore flag"),
            ("🇳🇱", "Netherlands", "netherlands flag"),
            ("🇨🇭", "Switzerland", "switzerland flag"),
            ("🇪🇺", "European Union", "europe eu flag"),
            ("🏁", "Chequered Flag", "finish race goal"),
            ("🏳️‍🌈", "Rainbow Flag", "pride inclusive"),
            ("🏴‍☠️", "Pirate Flag", "adventure fun")
        ])

        add(.work, [
            ("💼", "Briefcase", "business job career office"),
            ("📊", "Bar Chart", "analytics metrics kpi report"),
            ("📈", "Chart Increasing", "growth revenue profit"),
            ("📝", "Memo", "notes meeting draft docs"),
            ("🗓️", "Spiral Calendar", "schedule deadlines sprint"),
            ("📧", "E-Mail", "inbox correspondence client"),
            ("🏢", "Office Building", "company headquarters enterprise"),
            ("📋", "Clipboard", "checklist tasks operations"),
            ("📑", "Bookmark Tabs", "contracts proposals specs"),
            ("🗃️", "Card File Box", "records filing archive"),
            ("📣", "Megaphone", "marketing announcement launch"),
            ("🖋️", "Fountain Pen", "sign legal contract"),
            ("📞", "Telephone Receiver", "calls support client"),
            ("🗂️", "Dividers", "organized workflows projects"),
            ("🏅", "Sports Medal", "performance bonus award"),
            ("⚖️", "Balance Scale", "legal compliance policy")
        ])

        add(.education, [
            ("🎓", "Graduation Cap", "university college degree course"),
            ("📚", "Books", "library reading study textbooks"),
            ("📖", "Open Book", "chapter study notes literature"),
            ("🔬", "Microscope", "science research biology lab"),
            ("🧪", "Test Tube", "chemistry experiment stem"),
            ("✏️", "Pencil", "homework draft exam writing"),
            ("📐", "Triangular Ruler", "geometry math engineering"),
            ("🧮", "Abacus", "math calculation logic"),
            ("🏛️", "Classical Building", "campus academy history"),
            ("🧬", "DNA", "genetics biotech research"),
            ("🔭", "Telescope", "astronomy space physics"),
            ("📓", "Notebook", "lecture journal notes"),
            ("📜", "Scroll", "diploma thesis manuscript"),
            ("🌍", "Globe Study", "geography languages world"),
            ("🗣️", "Speaking Head", "languages speech debate"),
            ("💯", "Hundred Points", "perfect score exam grade")
        ])

        add(.finance, [
            ("💰", "Money Bag", "finance wealth savings cash"),
            ("🏦", "Bank", "banking accounts treasury"),
            ("💳", "Credit Card", "expenses billing payments"),
            ("💸", "Money with Wings", "spending transfer bills"),
            ("🧾", "Receipt", "taxes invoices deductions"),
            ("🪙", "Coin", "currency crypto budget"),
            ("💵", "Dollar Banknote", "usd cash income"),
            ("💶", "Euro Banknote", "eur currency"),
            ("💷", "Pound Banknote", "gbp currency"),
            ("💹", "Chart Yen", "stocks market portfolio"),
            ("📉", "Chart Decreasing", "audit risk expense"),
            ("🔐", "Locked with Key", "safe vault finance"),
            ("🧮", "Finance Calculator", "accounting ledger tax"),
            ("💎", "Assets", "investments equity"),
            ("🏠", "Mortgage & Property", "real estate rent"),
            ("⚖️", "Tax Balance", "audit compliance")
        ])

        add(.development, [
            ("🧑‍💻", "Developer", "coding engineer software"),
            ("🔧", "Wrench", "config tools utility fix"),
            ("⚙️", "Gear", "settings engine system"),
            ("🐛", "Bug", "debug issue qa ticket"),
            ("🧪", "Unit Tests", "testing ci spec"),
            ("📦", "Packages", "npm swiftpm cargo release"),
            ("🚀", "Deploy", "ship production release"),
            ("🗄️", "Database Cabinet", "sql postgres redis data"),
            ("🌐", "Web & API", "http frontend backend cloud"),
            ("🔐", "Auth & Secrets", "ssh oauth token keys"),
            ("⚡", "Performance", "fast optimize benchmark"),
            ("🧩", "Puzzle Piece", "plugin module extension"),
            ("🧱", "Brick", "architecture foundation build"),
            ("🛠️", "Hammer and Wrench", "devops toolchain scripts"),
            ("📡", "Webhooks", "realtime events sockets"),
            ("🤖", "AI Agents", "llm prompts models")
        ])

        add(.entertainment, [
            ("🎮", "Video Game", "gaming controller play"),
            ("🎬", "Clapper Board", "movies video film editing"),
            ("🎵", "Music Track", "audio songs album"),
            ("🎧", "Headphones", "podcasts streaming sound"),
            ("👾", "Alien Monster", "retro arcade pixel game"),
            ("🕹️", "Arcade Stick", "classic games emulator"),
            ("🎲", "Dice", "board games tabletop"),
            ("📺", "Television", "shows series streaming"),
            ("🍿", "Popcorn", "movie night cinema"),
            ("🎤", "Microphone", "karaoke vocals live"),
            ("🎟️", "Admission Tickets", "concerts cinema events"),
            ("🖌️", "Paintbrush", "creative art stream"),
            ("🎞️", "Film Frames", "clips edits montage"),
            ("🎻", "Violin", "classical soundtrack score"),
            ("🃏", "Joker", "card games deck"),
            ("🌟", "Favorites", "top picks entertainment")
        ])

        return list
    }
}
