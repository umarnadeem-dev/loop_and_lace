/// Predefined local Flutter asset images bundled under `assets/images/`.
///
/// Organized into `products`, `patterns`, `categories`, and `vendors`.
class LocalAssetOption {
  final String label;
  final String group;
  final String assetPath;

  const LocalAssetOption({
    required this.label,
    required this.group,
    required this.assetPath,
  });
}

class LocalImageGallery {
  const LocalImageGallery._();

  static const String defaultProductImage =
      'assets/images/products/berry_bunny.jpg';
  static const String defaultPatternImage =
      'assets/images/patterns/amigurumi_bunny.jpg';

  static const List<String> groups = [
    'All',
    'Products',
    'Patterns',
    'Categories',
    'Vendors',
  ];

  static const List<LocalAssetOption> productImages = [
    LocalAssetOption(
      label: 'Berry Bunny',
      group: 'Products',
      assetPath: 'assets/images/products/berry_bunny.jpg',
    ),
    LocalAssetOption(
      label: 'Granny Cardigan',
      group: 'Products',
      assetPath: 'assets/images/products/granny_cardigan.jpg',
    ),
    LocalAssetOption(
      label: 'Cozy Throw',
      group: 'Products',
      assetPath: 'assets/images/products/cozy_throw.jpg',
    ),
    LocalAssetOption(
      label: 'Granny Bag',
      group: 'Products',
      assetPath: 'assets/images/products/granny_bag.jpg',
    ),
  ];

  static const List<LocalAssetOption> patternImages = [
    LocalAssetOption(
      label: 'Amigurumi Bunny Pattern',
      group: 'Patterns',
      assetPath: 'assets/images/patterns/amigurumi_bunny.jpg',
    ),
    LocalAssetOption(
      label: 'Cardigan Pattern',
      group: 'Patterns',
      assetPath: 'assets/images/patterns/granny_square_cardigan.jpg',
    ),
    LocalAssetOption(
      label: 'Ripple Blanket Pattern',
      group: 'Patterns',
      assetPath: 'assets/images/patterns/ripple_blanket.jpg',
    ),
    LocalAssetOption(
      label: 'Tote Bag Pattern',
      group: 'Patterns',
      assetPath: 'assets/images/patterns/tote_bag_pattern.jpg',
    ),
  ];

  static const List<LocalAssetOption> categoryImages = [
    LocalAssetOption(
      label: 'Amigurumi',
      group: 'Categories',
      assetPath: 'assets/images/categories/amigurumi.jpg',
    ),
    LocalAssetOption(
      label: 'Wearables',
      group: 'Categories',
      assetPath: 'assets/images/categories/wearables.jpg',
    ),
    LocalAssetOption(
      label: 'Blankets',
      group: 'Categories',
      assetPath: 'assets/images/categories/blankets.jpg',
    ),
    LocalAssetOption(
      label: 'Bags',
      group: 'Categories',
      assetPath: 'assets/images/categories/bags.jpg',
    ),
  ];

  static const List<LocalAssetOption> vendorImages = [
    LocalAssetOption(
      label: 'Hina Crafts',
      group: 'Vendors',
      assetPath: 'assets/images/vendors/hina_crafts.jpg',
    ),
    LocalAssetOption(
      label: 'Sage Studio',
      group: 'Vendors',
      assetPath: 'assets/images/vendors/sage_studio.jpg',
    ),
    LocalAssetOption(
      label: 'Loop House',
      group: 'Vendors',
      assetPath: 'assets/images/vendors/loop_house.jpg',
    ),
    LocalAssetOption(
      label: 'Studio Logo',
      group: 'Vendors',
      assetPath: 'assets/images/vendors/studio_logo.png',
    ),
  ];

  static const List<LocalAssetOption> allOptions = [
    ...productImages,
    ...patternImages,
    ...categoryImages,
    ...vendorImages,
  ];

  static bool isValidLocalAssetPath(String path) {
    final trimmed = path.trim();
    return trimmed.startsWith('assets/images/') && !trimmed.contains('..');
  }

  static String categoryImageFor(String categoryName) {
    switch (categoryName.trim().toLowerCase()) {
      case 'wearables':
      case 'wearable':
        return 'assets/images/categories/wearables.jpg';
      case 'blankets':
      case 'blanket':
        return 'assets/images/categories/blankets.jpg';
      case 'bags':
      case 'bag':
        return 'assets/images/categories/bags.jpg';
      case 'amigurumi':
      default:
        return 'assets/images/categories/amigurumi.jpg';
    }
  }
}
