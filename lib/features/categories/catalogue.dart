// Stable branch/type identifiers from cherry-Backend #96. Only the parent
// uses a database ID. Keep each item in one place, including shortcuts.
const catalogue = <String, Map<String, String>>{
  'women': {
    'dresses': 'casual summer mini midi maxi evening shirt wrap jumper bodycon prom bridesmaid wedding',
    'tops': 't-shirts vests long-sleeved polos shirts blouses crop camisoles tunics bodysuits',
    'knitwear': 'jumpers cardigans knitted-vests roll-necks tops ponchos',
    'hoodies': 'pullover zip-up sweatshirts fleeces',
    'coats': 'winter raincoats puffers gilets trench parkas denim leather bomber lightweight faux-fur',
    'jeans': 'slim straight baggy skinny bootcut wide-leg boyfriend mom flared cropped',
    'trousers': 'casual cargo joggers leggings tailored wide-leg jeggings culottes cropped',
    'skirts': 'skorts mini midi maxi denim pleated pencil a-line',
    'shorts': 'denim casual cargo tailored cycling',
    'jumpsuits': 'jumpsuits dungarees playsuits',
    'suits': 'blazers waistcoats jackets trouser-suits skirt-suits',
    'sets': 'matching two-piece knitted tracksuits',
    'sportswear': 'tops bottoms shorts jackets football leggings skirts yoga sports-bras',
    'nightwear': 'pyjamas dressing-gowns onesies lounge-sets bottoms nightdresses tops',
    'underwear': 'thermals briefs knickers thongs bras bralettes lingerie-sets shapewear slips nursing-bras',
    'socks': 'everyday thermal trainer tights stockings hold-ups',
    'swimwear': 'shorts rash-vests swimsuits bikinis bikini-tops bikini-bottoms tankinis cover-ups sarongs',
    'footwear': 'trainers boots sandals sports slippers heels flats formal walking wellingtons flip-flops',
    'bundles': 'clothing textiles new-only',
  },
  'men': {
    'tops': 't-shirts vests long-sleeved polos rugby henley',
    'shirts': 'casual formal short-sleeved overshirts denim flannel',
    'knitwear': 'jumpers cardigans knitted-vests roll-necks half-zip',
    'hoodies': 'pullover zip-up sweatshirts fleeces',
    'coats': 'winter raincoats puffers gilets trench parkas denim leather bomber lightweight overcoats',
    'jeans': 'slim straight baggy skinny bootcut relaxed regular tapered',
    'trousers': 'casual cargo joggers chinos formal corduroy linen',
    'shorts': 'denim casual cargo tailored chino',
    'suits': 'blazers waistcoats jackets two-piece three-piece tuxedos trousers',
    'sportswear': 'tops bottoms shorts jackets football tracksuits rugby cycling running',
    'workwear': 'trousers shirts overalls jackets aprons',
    'nightwear': 'pyjamas dressing-gowns onesies lounge-sets bottoms',
    'underwear': 'thermals briefs boxers boxer-briefs trunks base-layers',
    'socks': 'everyday thermal trainer sports dress',
    'swimwear': 'shorts rash-vests trunks briefs',
    'footwear': 'trainers boots sandals sports slippers heels flats formal walking wellingtons flip-flops',
    'bundles': 'clothing textiles new-only',
  },
  'unisex': {
    'tops': 't-shirts vests long-sleeved polos shirts',
    'hoodies': 'pullover zip-up sweatshirts',
    'knitwear': 'jumpers cardigans knitted-vests',
    'coats': 'winter raincoats puffers gilets jackets',
    'jeans': 'slim straight baggy wide-leg relaxed',
    'trousers': 'casual cargo joggers leggings',
    'shorts': 'denim casual cargo sports',
    'jumpsuits': 'jumpsuits dungarees overalls',
    'sportswear': 'tops bottoms tracksuits team-shirts',
    'nightwear': 'pyjamas dressing-gowns onesies lounge-sets',
    'underwear': 'thermals pants',
    'socks': 'everyday thermal tights stockings',
    'swimwear': 'shorts rash-vests swimsuits',
    'footwear': 'trainers boots sandals sports slippers shoes',
    'bundles': 'clothing textiles new-only',
  },
  'children': {
    'baby':
        'bodysuits sleepsuits rompers baby-grows outfits cardigans trousers dresses jackets '
        'pramsuits hats booties',
    'tops': 't-shirts vests long-sleeved polos shirts blouses',
    'knitwear': 'jumpers cardigans',
    'hoodies': 'pullover zip-up sweatshirts fleeces',
    'coats': 'winter raincoats puffers gilets jackets snowsuits',
    'dresses': 'casual summer occasion',
    'skirts': 'skorts skirts',
    'jeans': 'jeans',
    'trousers': 'casual cargo joggers leggings chinos',
    'shorts': 'denim casual cargo sports',
    'jumpsuits': 'jumpsuits dungarees playsuits',
    'school':
        'shirts blouses polos jumpers cardigans blazers trousers skirts pinafores dresses ties '
        'pe-kits',
    'sportswear': 'tops bottoms tracksuits rugby football dancewear gymnastics',
    'occasionwear': 'suits waistcoats party-dresses bridesmaid formal',
    'fancy-dress': 'costumes dressing-up themed',
    'nightwear': 'pyjamas dressing-gowns onesies nightdresses',
    'underwear': 'boxers pants briefs vests',
    'socks': 'everyday tights',
    'swimwear': 'shorts rash-vests swimsuits trunks sets',
    'footwear':
        'trainers boots sandals sports slippers school wellingtons pre-walkers first-walkers '
        'plimsolls',
    'bundles': 'clothing textiles new-only baby',
  },
  'accessories': {
    'bags': 'handbags shoulder crossbody totes clutches backpacks holdalls bum-bags gym laptop',
    'wallets': 'purses wallets cardholders coin-purses',
    'headwear': 'caps beanies bucket sun berets fascinators headbands headscarves',
    'scarves': 'scarves shawls wraps snoods',
    'belts': 'waist trouser fashion braces',
    'gloves': 'gloves mittens fingerless',
    'jewellery': 'necklaces bracelets rings brooches charms anklets cufflinks',
    'hair': 'clips scrunchies hairbands bows',
    'formal': 'ties bow-ties pocket-squares tie-clips',
    'travel': 'luggage-tags passport-holders organisers wash-bags',
    'bundles': 'accessories',
  },
  'books': {
    'fiction':
        'science-fiction fantasy crime-and-mystery thrillers-and-suspense romance historical '
        'contemporary literary horror adventure classics humour-and-satire dystopian western '
        'short-stories comics-and-graphic-novels manga poetry-and-plays general',
    'non-fiction':
        'biography-and-memoir history true-crime science-and-nature environment '
        'technology-and-computing business-and-economics personal-finance politics-and-society law '
        'psychology philosophy religion-and-spirituality health-and-wellbeing self-help '
        'parenting-and-family food-and-drink travel-and-guides sport-and-outdoors '
        'art-design-and-photography music-film-and-performing-arts crafts-and-hobbies '
        'home-and-garden fashion-and-beauty education-and-textbooks languages reference '
        'essays-and-journalism humour general',
    'bundles': 'books',
  },
  'toys & games': {
    'toys': 'soft-toys figures dolls building-sets pretend-play',
    'tabletop': 'board-games card-games jigsaws puzzles',
    'bundles': 'toys games-and-puzzles',
  },
  'music': {
    'music': 'vinyl cds cassettes',
    'bundles': 'cds-and-vinyl',
  },
  'film & games': {
    'film-and-tv': 'dvds blu-rays box-sets',
    'video-games': 'console handheld pc',
    'bundles': 'dvds-and-games',
  },
  'bric-a-brac': {
    'home-decor': 'ornaments picture-frames wall-art vases',
    'stationery': 'notebooks postcards bookmarks greetings-cards',
    'collectables': 'stamps souvenir-spoons decorative-plates',
    'bundles': 'bric-a-brac',
  },
};
