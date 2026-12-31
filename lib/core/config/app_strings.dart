class AppStrings {
  // General
  static const appName = 'cherry';
  static String formatAppVersion(String version, String buildNumber) {
    final trimmedVersion = version.trim();
    if (trimmedVersion.isEmpty) {
      return '';
    }
    final trimmedBuild = buildNumber.trim();
    if (trimmedBuild.isEmpty || trimmedBuild == trimmedVersion) {
      return 'Version $trimmedVersion';
    }
    return 'Version $trimmedVersion (Build $trimmedBuild)';
  }

  static const greeting = 'Hello';
  static const exclamationMark = '!!';
  static const or = 'or';
  static const next = 'NEXT';
  static const skip = 'SKIP';
  static const continueText = 'Continue';
  static const retry = 'Retry';
  static const share = 'Share';
  static const cancel = 'Cancel';
  static const back = 'Back';
  static const nextButton = 'Next';

  // Auth & Login
  static const login = 'Login';
  static const register = 'Sign Up';
  static const createAccount = 'Create Account';
  static const loginToContinue = 'Login to continue';
  static const continueWithEmail = 'Continue with email';
  static const browseAsGuest = 'Browse as guest';
  static const continueWithApple = 'Continue with Apple';
  static const continueWithGoogle = 'Continue with Google';
  static const forgotPassword = 'Forgot password?';
  static const noAccountPrompt = 'Don’t have an account?';
  static const createOne = 'Create one';
  static String showPassword(String fieldLabel) =>
      'Show ${fieldLabel.toLowerCase()}';
  static String hidePassword(String fieldLabel) =>
      'Hide ${fieldLabel.toLowerCase()}';
  static const forgotPasswordInstruction =
      'Please type your email and we’ll get in touch';
  static const usernameSetupTitle = 'Who is this?';
  static const usernameSetupSubtitle = "Enter the name you'd like to go by.";
  static const usernameSetupHint = 'Username';
  static const usernameTakenError = 'Username is already taken.';
  static const usernameSaveFailed =
      'Could not save username. Please try again.';
  static const email = 'Email';
  static const sendEmail = 'Send email';
  static const userCheck = 'Not you';
  static const welcome = 'Welcome!';

  // Dashboard
  static const dashboard = 'Dashboard';
  static const search = 'Search';
  static const loadingProducts = 'Loading products...';
  static const failedToLoadProducts = 'Failed to load products';
  static const unknownErrorOccurred = 'Unknown error occurred';
  static const genericError = 'Oops! Something went wrong';
  static const noProductsAvailable = 'No products available';

  // Messages
  static const messages = 'Messages';
  static const emptyStateSearchText = 'No products found... 🔎';
  static const emptyStateMessageText = 'No messages just yet... 😢';

  // Profile
  static const profile = 'My Profile';
  static const profileText = "Profile";
  static const profileUserInfoTitle = 'Profile';
  static const profileUserInfoSectionUser = "User";
  static const profileUserInfoSectionFollowing = "following";
  static const profileUserInfoSectionFollowers = "followers";
  static const profileUserInfoSectionBuyerDiscount = "Donor discounts active";
  static const profileUserInfoSectionBuyerAwards = "Awards";
  static const profileUserInfoSectionBuyerReviews = "Reviews";
  static const profileUserInfoLocation = "United Kingdom";
  static const profileUserInfoUsername = "User.001";
  static const profileUserOrders = "Orders";
  static const profileUserLiked = "Liked";
  static const profileUserListings = "Listings";
  static const profileListingsLoading = 'Loading your listings';
  static const profileListingsLoadFailed = 'We could not load your listings.';
  static const profileListingsEmpty = 'You have not listed anything yet.';
  static const profileListingsCreate = 'List an item';
  static const profileListingsLoadMore = 'Load more listings';
  static const publicProfileTitle = 'Profile';
  static const publicProfileFallbackTitle = 'Public profile';
  static const publicProfileLoading = 'Loading profile';
  static const publicProfileUnavailable = 'This profile is unavailable.';
  static const publicProfileLoadFailed =
      'We couldn’t load this profile. Please try again.';
  static const publicProfileListingsTitle = 'Listings';
  static const publicProfileListingsEmpty = 'No public listings at the moment.';
  static const publicProfileListingsLoadingMore = 'Loading more listings';
  static const publicProfileListingsLoadMoreFailed =
      'We couldn’t load more listings.';

  // Edit profile
  static const addProfilePhoto = 'Add photo';
  static const changeProfilePhoto = 'Change photo';
  static const profilePhotoTypeError =
      'Choose a JPEG, PNG, WebP, HEIC or HEIF photo.';
  static const profilePhotoSizeError = 'Choose a photo smaller than 5 MiB.';
  static const editProfileTitle = 'Edit profile';
  static const editProfileFirstNameLabel = 'First name';
  static const editProfileUsernameLabel = 'Username';
  static const editProfilePhoneLabel = 'Phone number';
  static const editProfilePhoneInternationalFormat =
      'Use +44 instead of the first 0 in your phone number.';
  static const editProfileEmailHelper = 'Email cannot be changed here';
  static const editProfileSave = 'Save changes';
  static const editProfileSaveSuccess = 'Profile updated';
  static const editProfileSaveFailed =
      'Could not update profile. Please try again.';
  static const editProfileUsernameNotSaved =
      'Your details were saved, but the username could not be updated. Please try the username again.';
  static const profileListingsLoadMoreFailed =
      'We could not load more listings.';
  static const profileListingUntitled = 'Untitled listing';
  static const profileListingPriceUnavailable = 'Price unavailable';
  static const profileUserBuyerDisc = "Donor discounts";
  static const myOrdersTitle = 'My Orders';
  static const myOrdersLoading = 'Loading your orders';
  static const myOrdersEmpty = 'You have no orders yet.';
  static const myOrdersLoadFailed =
      'We could not load your orders. Please try again.';
  static const myOrdersRefreshFailed = 'We could not refresh your orders.';
  static const myOrdersStatusUnavailable = 'Status unavailable';
  static const myOrdersAwaitingConfirmation = 'Awaiting confirmation';
  static const myOrdersOther = 'Other orders';
  static const myOrdersConfirmed = 'Confirmed';
  static const myOrdersDisputed = 'Disputed';
  static const myOrdersPriceUnavailable = 'Price unavailable';
  static const myOrdersSizeUnavailable = 'Size unavailable';
  static const likedItemsTitle = 'Liked Items ❤️';
  static const likedItemsTab = 'Liked items';
  static const likedCharitiesTab = 'Liked charities';
  static const likedItemsEmptyTitle = 'No likes??? 👀';
  static const likedItemsEmptyBody =
      'Tap the heart on anything you want to find again.';
  static const likedItemsBrowseProducts = 'Browse products';
  static const likedItemsLoadError = 'We couldn’t load your liked items.';
  static const likedCharitiesEmptyTitle = 'No liked charities yet';
  static const likedCharitiesEmptyBody =
      'Tap the heart on any charity you want to find again.';
  static const likedCharitiesBrowseCharities = 'Browse charities';
  static const likedCharitiesLoadError =
      'We couldn’t load your liked charities.';

  // Profile: Donations & Activity
  static const profileUserActivityBought = 'Bought';
  static const profileUserActivitySold = 'Sold';
  static const profileUserActivityTotal = 'Total';
  static const profileUserDonationSummary = 'User Donation Summary';
  static const profileYourDonationImpact = 'Your Donation Impact';
  static const publicProfileDonationImpact = 'Donation Impact';
  static const publicProfileImpactEmpty = 'No charity impact recorded yet.';
  static const profileGenerosityChangesLives =
      'See how your generosity changes lives';
  static const profileUserDonationTotal = 'Total';
  static const profileUserDonationTotalAmount = 'Total Amount';
  static const profileUserDonationTotalItems = 'Total Items Donated';
  static const profileUserDonationTotalItemsSold = 'Total Items Sold';
  static const profileUserDonationTotalItemsBought = 'Total Items Bought';
  static const profileUserDonationTotalItemsReceived = 'Total Items Received';
  static const profileUserDonationTotalItemsGiven = 'Total Items Given';
  static const profileUserDonationTotalItemsReceivedFromOthers =
      'Total Items Received from Others';
  static const profileUserDonationTotalItemsGivenToOthers =
      'Total Items Given to Others';
  static const profileUserDonationTotalItemsSoldToOthers =
      'Total Items Sold to Others';
  static const profileUserDonationTotalItemsBoughtFromOthers =
      'Total Items Bought from Others';

  // Home
  static const charityOfText = "Charity of";
  static const weekText = "the week";
  static const browseItemsText = "Browse pledged items";
  static const learnMoreText = "and learn more about";
  static const workHereText = "the work they do here!";
  static const discoverText = "Discover";
  static const popularText = "Popular";
  static const smallerCharitiesText = "Smaller Charities";
  static const localToYouText = "Local to you";
  static const discoverSomethingText = "Discover something beautiful...";

  // Categories
  static const categoriesText = "Categories";
  static const charitiesText = "Charities";
  static const postageSizesText = "Postage Sizes";
  static const exploreText = "Explore Charities";
  static const accessoriesText = "Accessories";
  static const booksText = "Books";
  static const childrenText = "Children";
  static const designerText = "Designer";
  static const dvdText = "DVDs & Video Games";
  static const menText = "Men";
  static const profilesText = "Profiles";
  static const toysText = "Toys & Board Games";
  static const unisexText = "Unisex";
  static const womenText = "Women";
  static const failedToLoadCategories = 'Failed to load categories';
  static const loadingCategories = 'Loading categories...';
  static const noCategoriesAvailable = 'No categories available';

  // Photo Upload
  static const coverPhoto = 'Cover photo';
  static const reorderPhotosHint = 'Hold and drag to reorder photos';
  static const previewPhotoHint = 'Tap to preview this photo';
  static const addMorePhotos = 'Add more photos';
  static const removePhoto = 'Remove photo';
  static String photoPosition(int position, int total) =>
      'Photo $position of $total';

  static const takePhoto = 'Upload or take new photos';
  static const cameraPhoto = 'Take Photo';
  static const galleryPhoto = 'Choose from Gallery';
  static const galleryPhotoMultiple = 'Gallery Photo (Multiple)';
  static const takePhotoInstruction =
      'Upload clear, high-quality images to help your items shine. The more angles the better.';
  static const errorPickingImage = 'Error picking image';
  static const cameraPermissionTitle = 'Camera Access Required';
  static const cameraPermissionRationale =
      'cherry needs camera access so you can take photos of items to list or donate on the marketplace.';
  static const cameraPermissionDeniedTitle = 'Camera Access Needed';
  static const cameraPermissionDeniedMessage =
      'Camera permission is required to take photos for your item listing. Please allow camera access in your device settings to continue.';
  static const cameraPermissionPermanentlyDeniedTitle =
      'Camera Permission Disabled';
  static const cameraPermissionPermanentlyDeniedMessage =
      'Camera access has been disabled for cherry. Open Settings and allow camera access, then try again.';
  static const permissionTryAgain = 'Try Again';
  static const ok = 'OK';
  static const openSettings = 'Open Settings';
  static const tapToAddPhotos = 'Tap to add photos (multiple allowed)';
  static const catchEyesText = "Catch eyes by using quality photos!";
  static const photosTipPopupHeading = "Your photos should...";
  static const clearWellLit = "Be clear and well lit.";
  static const multipleAngles =
      "Show multiple angles, including front view, back view, tags & labels, close-up details and any flaws.";
  static const noFilters = "No wacky filters or over-editing.";
  static const showItOff =
      "If you’re comfortable, get it on & show it off! If not, something for reference is great!";
  static const learnHow = "Learn How";
  static const thoughtsOnUpload = "Thoughts on our upload process?";
  static const giveFeedback = "Give feedback";

  // Donation
  static const donationsText = "Donate";
  static const donationOptionsText = "Donation Options";
  static const giveYourBuyerText =
      "Give your buyer the option pick a cause they care about.";
  static const easyWayText =
      "Its an easy way to make your listing more impactful.";
  static const openToOtherCharitiesText = "Open to other charities";
  static const openToOffersText = "Open to offers";
  static const applicableForBuyerDiscountsText =
      "Applicable for donor discounts";
  static const donorDiscountsActiveText = "Donor discounts active";
  static const donorDiscountsInactiveText = "Donor discounts inactive";

  // Donation Fields
  static const titleText = "Title";
  static const descriptionText = "Description";
  static const categoryText = "Category";
  static const charityDescription =
      'Supporting communities through various charitable initiatives and programs.';
  static const charityText = "Charity";
  static const selectOptionText = 'Tap to choose';
  static const charityError = 'Failed to load charities';
  static const postageSizeInfoError = 'Failed to load postage sizes';
  static const loadCharities = 'Loading charities...';
  static const noCharitiesAvailable = 'No charities available';
  static const noPostageSizeInfosAvailable = 'No postage sizes available';
  static const searchCharities = 'Search charities';
  static const seeMore = 'See More';
  static const priceText = "Price";
  static const conditionText = 'Condition';
  static const enterCustomPrice = 'Enter Custom Price';
  static const pleaseEnterPrice = 'Please enter a price';
  static const pleaseEnterValidPrice = 'Please enter a valid price';

  // Donation Validation
  static const pleaseSelectAllDropdowns = 'Please select all dropdowns';
  static const pleaseSelectCategory = 'Please select a category';
  static const pleaseSelectCharity = 'Please select a charity';
  static const pleaseChoosePostageSize = 'Please choose a size for postage';
  static const pleaseAddPhoto = 'Please add at least one photo';
  static const submitDonation = 'Donate';

  // Donation Submission
  static const donationSubmittedSuccessfully =
      'Donation submitted successfully!';
  static const unexpectedErrorOccurred = 'An unexpected error occurred';
  static const userNotAuthenticated = 'User not authenticated';
  static const failedToUploadImages = 'Failed to upload images';
  static const failedToSubmitDonation = 'Failed to submit donation';

  // Donation Success
  static const congratulations = 'Congratulations!';
  static const itemUploadedSuccessfully =
      'Your Item has been Successfully Uploaded.';

  // Product Page
  static const productSold = 'Sold';
  static const productSoldCongratulations = 'Congratulations on your sale!';
  static const productSoldNextSteps =
      'Please check your email inbox for updates and instructions on what to do next.';
  static String openPhoto(int number, int total) =>
      'View full photo $number of $total';
  static String photoViewerPosition(int number, int total) =>
      '$number of $total';
  static String photoLabel(int number, int total) => 'Photo $number of $total';
  static const closePhotoViewer = 'Close photo viewer';
  static const previousPhoto = 'Previous photo';
  static const nextPhoto = 'Next photo';
  static const photoViewerDismissHint = 'Swipe up or down to close';
  static const photoUnavailable = 'This photo could not be loaded.';
  static const photoLoading = 'Loading photo';
  static const productPageDescription = "Description";
  static const productPageDonatingTo = 'Donating to';
  static const productPageCharityLearnMore = 'Learn More';
  static const productPageBuyerDiscountActive = 'Donor discounts active';
  static const productPageDonorDiscountInactive = 'Donor discounts inactive';
  static const productPageDonorDiscountInactiveDetail =
      'Donor Discounts Currently Inactive';
  static const productPageBuy2Get1HalfPrice = 'Buy 2 get 1 half price';
  static const productPageOpenToOtherCharities = 'Open to other charities';
  static const productPageRequestOtherCharity = 'Request other charity';
  static const productPageMakeOffer = 'Make Offer';
  static const productPageBuyNow = 'Buy Now';
  static const productPageYourListing = 'Your listing';
  static const productPageLoadFailed =
      'We could not load this listing. Please try again.';
  static const productPageMoreActions = 'More actions';
  static const productPageReportProduct = 'Report item';
  static const productPageReportSeller = 'Report seller';
  static const productPageBlockSeller = 'Block seller';
  static const productPageReportProductTitle = 'Report this item';
  static const productPageReportSellerTitle = 'Report this seller';
  static const productPageReportReasonPrompt = 'Choose a reason';
  static const productPageReportMessageLabel = 'Add details';
  static const productPageReportMessageHint = 'Tell us what happened';
  static const productPageReportKeyboardDone = 'Done';
  static const productPageReportSubmit = 'Submit report';
  static const productPageReportSubmitted = 'Report submitted';
  static const productPageReportFailed = 'Could not submit this report';
  static const productPageBlockSellerTitle = 'Block this seller?';
  static const productPageBlockSellerMessage =
      'You will no longer see this seller\'s profile or listings.';
  static const productPageBlockSellerConfirm = 'Block seller';
  static const productPageBlockSellerSuccess = 'Seller blocked';
  static const productPageBlockSellerFailed = 'Could not block this seller';
  static const productPageCancel = 'Cancel';
  static const giveInStyle = 'Give in Style!';
  static const productIncl = 'Incl.';
  static const askSeller = 'Ask seller';
  static const likeProduct = 'Like product';
  static const unlikeProduct = 'Unlike product';
  static const likeCharity = 'Like charity';
  static const unlikeCharity = 'Unlike charity';

  // Checkout
  static const checkoutTitle = 'Checkout';
  static const checkoutOrderTotal = 'Order total';
  static const checkoutSecurityFee = 'Purchase security fee';
  static const checkoutPostage = 'Postage';
  static const checkoutTotal = 'Total';
  static const checkoutDeliveryOption = 'Delivery option';
  static const checkoutDeliveryDetails = 'Delivery details';
  static const checkoutShipToPickup = 'Ship to pick-up point';
  static const checkoutShipToHome = 'Ship to home';
  static const checkoutHomeSubtitle = 'From £2.99';
  static const checkoutChoosePickupPoint = 'Choose a pick-up point';
  static const checkoutLocker = 'Locker';
  static const checkoutPickupPoint1 = 'Pick-up Point 1';
  static const checkoutPickupPoint2 = 'Pick-up Point 2';
  static const checkoutPickupPoint3 = 'Pick-up Point 3';
  static const checkoutPickupAddress1 = 'Address 1';
  static const checkoutPickupAddress2 = 'Address 2';
  static const checkoutPickupAddress3 = 'Address 3';
  static const checkoutPayment = 'Payment';
  static const checkoutChoosePayment = 'Choose a payment method';
  static const checkoutSecure = 'This is a secure checkout';
  static const checkoutPay = 'Pay';
  static const checkoutPaymentSuccessful = 'Payment Successful';
  static const checkoutOrderPlaced = 'Order Placed 🎉';
  static const checkoutThankYou = 'Thank you';
  static const checkoutEscrowInfo =
      "Your payment is sent to the charity as soon as you confirm you're happy "
      'with the order!';
  static const checkoutTrackOrders = 'Track Orders';
  static const checkoutImpactSummary = 'Impact Summary';
  static const checkoutReview = 'Review';
  static const checkoutContinueShopping = 'Continue Shopping';
  static const checkoutDeliveryOptionRequired =
      'Please choose a delivery option';
  static const checkoutPickupLockerRequired = 'Please select a pick-up locker';
  static const checkoutPaymentMethodRequired = 'Please select a payment method';
  static const checkoutShippingMethodRequired =
      'Please choose a valid shipping method';
  static const checkoutPickupDetailsIncomplete =
      'Selected pick-up point is missing address details';
  static const checkoutFindNearestPickupPoints = 'Find pick-up points';
  static const checkoutNearestPickupPoints = 'Nearest pick-up points';
  static const checkoutMobilePhoneRequired =
      'A mobile phone number is required for InPost pickup';
  static const checkoutRecipientNameRequired =
      'Your name is required for pickup delivery.';
  static const checkoutPickupOnlyCurrently =
      'Only pick-up point delivery is currently available.';
  static const checkoutPickupPostcodeRequired = 'Please enter a postcode';
  static const checkoutPickupPostcodeInvalid =
      'Please enter a valid UK postcode';
  static const checkoutOwnProductNotAllowed =
      'You cannot buy your own listing.';

  // Card Details
  static const cardDetailsTitle = 'Card Details';
  static const cardDetailsCardNumber = 'Card Number';
  static const cardDetailsCardNumberHint = '1234 5678 9012 3456';
  static const cardDetailsExpiryHint = 'MM/YY';
  static const cardDetailsCvcHint = 'CVC';
  static const cardDetailsSaveCard = 'Save card details for future payments';
  static const cardDetailsCountryOrRegion = 'Country or region';
  static const cardDetailsAgreeToSave =
      'Agree to save these card details for faster checkout. '
      'You can remove the card anytime in settings, under payments.';
  static const cardDetailsSaveAndUse = 'Save and use this card';
  static const cardDetailsSave = 'Save';

  // Payment Methods
  static const paymentMethodsTitle = 'Payment Methods';
  static const paymentMethodsInfo =
      'Your payment information will never be shared with the seller';
  static const paymentMethodsChoose = 'Choose a payment method';
  static const paymentMethodsCard = 'Card';
  static const paymentMethodsGooglePay = 'Pay with Google Pay';
  static const paymentMethodsApplePay = 'Pay with Apple Pay';
  static const paymentMethodsPay = 'Pay';

  // Purchase Security
  static const purchaseSecurityHeading = "Purchase Security";
  static const purchaseSecuritySubHeading =
      "Learn how we calculate the Purchase Security fee";
  static const purchaseSecurityButtonText = "Got it";

  // Refund Policy
  static const refundPolicyHeading = "Refund Policy";
  static const refundPolicyConditionsHeading =
      "You can receive a refund if your order:";
  static const refundPolicyConditionOne = "was never shipped or is lost";
  static const refundPolicyConditionTwo = "arrives damaged";
  static const refundPolicyConditionThree = "is significantly not as described";
  static const refundPolicyBodyTextStart = "You have ";
  static const refundPolicyBodyTextBold = "2 days to submit your claim";
  static const refundPolicyBodyTextEnd =
      " from when you're notified that an item was delivered, even if the item never arrived.";
  static const refundPolicyReturns = "Learn more in our ";
  static const refundPolicyLinkText = "Refund Policy";

  // Secure Transactions
  static const secureTransactionsHeading = "Secure Transactions";
  static const secureTransactionsBodyOne =
      "Your money is held securely throughout the entire transaction. "
      "We won’t release the funds to the charity until you receive and confirm (‘OK’) your order. "
      "Failing this, all funds will be held securely for a short duration, then 100% of the funds will be released to the charity.";
  static const secureTransactionsBodyTwo =
      "Payments are encrypted by our payment partner, so your money is always sent and received safely.";
  static const secureTransactionsBodyThreeBold =
      "The seller will never see your payment details.";

  // Support
  static const yourSupportHeading = "Your Support";
  static const yourSupportBody =
      "Reach out to our support at any time with any issues, disputes questions, guidance or anything else- they’re here to help!";
  static const supportMissionHeading = "Support Our Mission";
  static const supportMissionBoldTextSpan =
      "cherry is a nonprofit CIC (Community Interest Company) limited by guarantee, ";
  static const supportMissionNormalTextSpan = "NOT by shares.";
  static const supportMissionPlainText = "Meaning ";
  static const supportMissionPinkText =
      "we will NEVER work in the interests of profiteers.";
  static const supportMissionBodyText =
      "When you buy on cherry, you’re helping in our mission to support charities online, "
      "combat fast fashion, reduce waste, maintain a transparent platform and so much more! Thank you.";

  // Settings
  static const settingsText = "Settings";
  static const darkModeText = "Dark mode";
  static const darkModeAltText = "Dark Mode";
  static const listListingsText = "Hide Listings";
  static const listListingsAltText = "Hide Listings";
  static const showImpactTrackerText = "Show impact tracker on profile";
  static const impactVisibilityLoadError = 'Could not load your visibility setting.';
  static const impactVisibilityUpdateError =
      "Could not update your impact tracker visibility";
  static const deleteAccountText = "Delete Account";
  static const accountText = "Account";
  static const languageText = "Language";
  static const englishText = "English";
  static const securityText = "Security";
  static const aboutUsText = "About us";
  static const legalInformationText = "Legal information";
  static const privacyPolicyText = "Privacy Policy";
  static const termsAndConditionsText = "Terms and Conditions";
  static const communityRulesText = "Community Rules";
  static const legalAcceptanceIntroText =
      "I confirm I am 18 years of age or older and agree to the";
  static const legalAcceptanceAndText = "and";
  static const legalAcceptanceRequiredText =
      "You must confirm you are at least 18 years old and accept the Terms and Conditions and Community Rules.";
  static const legalDocumentLoadErrorText =
      "We couldn't load this legal document. Please try again.";
  static const cookieSettingsText = "Cookie settings";
  static const logOutText = "Log out";
  static const supportText = "Support";
  static const shopText = "Shop";
  static const personalText = "Personal";
  static const shippingAddressText = "Shipping Address";
  static const paymentMethodsText = "Payment methods";
  static const postageText = "Postage";
  static const chatWithUsText = "Chat with us";
  static const faqText = "FAQ'S";
  static const contactText = "Contact";
  static const contactUrl = "https://cherry.org.uk/contact";
  static const adText = "Ad";

  // Country & Currency
  static const countryText = "Country";
  static const unitedKingdomText = "United Kingdom";
  static const currencyText = "Currency";
  static const poundText = "£ GBP";
  static const sizesText = "Sizes";
  static const ukText = "UK";

  // Address
  static const address = 'Address';
  static const postCode = 'Postcode';
  static const city = 'City';
  static const mobilePhoneNumber = 'Mobile phone number';
  static const useAsDefaultAddress = 'Use as my Default address';
  static const wantToShareLocation = 'Do you want to share your location?';
  static const noPickupPointAvailable =
      'Pick-up points are currently unavailable. Please try again later.';
  static const loadingPickupPoint = 'Loading pick-up points...';
  static const failedToLoadPickupPoint = 'Failed to load pick-up points';

  // Discover
  static const itemsInSupportText = "Items in support";
  static const seeAllText = "See All";
  static const currencySymbol = "£";

  // Professional
  static const professional = 'Charities';
  static const signUpInstruction = 'Click below to sign up as a charity';

  //Faqs
  static const generalInfo = 'General Info';
  static const whatIsCherryQuestion = 'What is cherry?';
  static const whatIsCherryAnswer =
      'Cherry is a platform connecting buyers and sellers where all proceeds go to charity. Our mission is to help you give in style and show you the power of second-hand shopping.';
  static const whoCanSellQuestion = 'Who can sell on cherry?';
  static const whoCanSellAnswer =
      'Cherry is open to anyone looking to sell their items on behalf of charity, so the funds go to something positive, and the climate doesn\'t take another hit from fast-fashion4. It also gives any charity, large or small, the opportunity to make money online without expensive overheads5.';
  static const offers = 'Offers';
  static const howDoIOfferQuestion = 'How do I make an offer?';
  static const howDoIOfferAnswer =
      'Use the Make an offer button to start the negotiation. Friendly offers can lead to friendly outcomes.';
  static const offerDeclinedQuestion = 'What happens if my offer is declined?';
  static const offerDeclinedAnswer =
      'If the seller says no, you can feel free to make another offer or find another item. If the offer doesn\'t meet the seller\'s expectations, they may send a counteroffer.';
  static const selling = 'Selling';
  static const prohibitedQuestion = 'What items can’t I sell?';
  static const prohibitedAnswer =
      'Please don’t list any of these items on cherry, even under bric-a-brac.\n\n'
      '• Electronics, batteries, electrical or remote-controlled toys\n'
      '• Dummies, feeding equipment, car seats, cot mattresses and safety equipment\n'
      '• Food, medicines, cosmetics or toiletries\n'
      '• Earrings, watches, sunglasses or prescription eyewear\n'
      '• Alcohol, tobacco, vapes and other age-restricted goods or media\n'
      '• Weapons, knives, hazardous, recalled, unsafe, stolen or counterfeit goods\n'
      '• Digital downloads, activation codes, accounts or gift cards\n'
      '• Incomplete board games or puzzles, or media that doesn’t work fully\n\n'
      'Underwear, socks, hosiery, bras, shapewear, thermals worn as underwear, fashion bodysuits and swimwear '
      'must be brand new, unworn and unwashed. Show the original tags or sealed packaging in a photo.\n\n'
      'For more details, go to Settings > Legal information > Community Rules.';

  static const listItemQuestion = 'How do I list an item?';
  static const listItemAnswer =
      'First, download the free Cherry app. Once you have the app, take clear photos and fill in the details. Essential details that cannot be skipped include Photos (at least 1), Title, Category, Price, and Quality Rating. The app will guide you by showing similar listings to help you decide on the price.';
  static const pickCharityQuestion = 'Can I pick the charity?';
  static const pickCharityAnswer =
      'Yes, you can choose a charity you\'re familiar with or browse available options. If you\'re unsure or leave the decision blank, the charity choice will automatically be left to the buyer. Selecting "Other Charities ok" ensures potential buyers can request a different charity, though the seller has the final say.';
  static const buying = 'Buying';
  static const deliveryOptionsQuestion = 'What delivery options are there?';
  static const deliveryOptionsAnswer =
      'When the item is in checkout, you can choose between available delivery options, such as standard and express. If you add multiple items to your bag, you\'ll have to select \'Cherry delivery\', which uses EVRi to collect and deliver all items.';
  static const purchaseSecurityQuestion = 'What is purchase security?';
  static const purchaseSecurityAnswer =
      'Purchase Security is a mandatory fee (typically 3-8% of the item price before postage or kept between 6-8% of the total cost ) paid on each transaction to safeguard your money and ensure information is protected. It provides protection for your purchases, extra measures against fraud, and support from the Cherry team.';
  static const trustAndSafety = 'Trust & Safety';
  static const transactionSafetyQuestion =
      'How does cherry keep transactions safe?';
  static const transactionSafetyAnswer =
      'Cherry maintains a high standard of security through proactive tools and policies. Key safety measures include: Purchase Security (mandatory Buyer Protection) , Secure Transactions (all payments are securely held and encrypted) , Anti-Spam Tools , Data Protection , and Risk Scoring (predictive analysis to identify suspicious activities).';
  static const refundPolicyQuestion = 'What’s the refund policy?';
  static const refundPolicyAnswer =
      'Your order is protected when paying through Cherry, and you\'ll get a refund if your item doesn\'t arrive, is damaged in transit, or is significantly not as described (SNAD). You must submit a claim within 7 days of being notified the item should have been delivered or seems lost. Unless otherwise agreed, the buyer must cover the cost of the return';

  // Charity Profile
  static const charityProfileTitle = 'Charity';
  static const charityProfileLocation = 'United Kingdom';
  static const charityProfileViewButton = 'View Charity Profile';
  static const charityProfileNoDescription =
      'A description is not available for this charity yet.';
  static const charityProfileEmptyListings =
      'No items are currently listed on behalf of this charity.';
  static const charityProfileListAnItem = 'List an item for this charity';
  static const charityProfileUnavailable =
      'This charity profile is unavailable.';
  static const charityProfileLoadError =
      'Unable to load this charity profile right now.';
  static const charityProfileBlockedMessage =
      'You have blocked this charity. Their listings are hidden for your account.';
  static const reportCharityMenuLabel = 'Report charity';
  static const blockCharityMenuLabel = 'Block charity';
  static const reportCharityConfirmTitle = 'Report charity?';
  static const reportCharityConfirmBody =
      'Would you like to report this charity for review by our team?';
  static const reportCharityConfirmAction = 'Continue to report';
  static const blockCharityConfirmTitle = 'Block charity?';
  static const blockCharityConfirmBody =
      'Are you sure you want to block this charity? You will no longer see listings on behalf of this charity.';
  static const blockCharityConfirmAction = 'Block charity';
  static const charityBlockedFeedback = 'Charity blocked.';
  static const charityReportedFeedback = 'Thank you for your report.';
}
