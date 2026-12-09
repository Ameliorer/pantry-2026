import 'package:material_ui/material_ui.dart';

import 'package:pantry/ui/widgets/product_image_placeholder.dart';

/// Photo d'un produit, avec sa vignette de remplacement.
///
/// **Ce widget n'est pas l'objet du TP.** Il est fourni tout écrit : trois
/// états d'image à câbler n'apprennent rien de plus que les quatre états de
/// l'écran, et son code est toujours le même.
///
/// Trois cas, tous atteignables avec le jeu de données du cours :
///
///  - pas d'URL : la fiche n'a pas de photo ;
///  - chargement en cours : l'image arrive par le réseau, depuis le serveur
///    d'images d'Open Food Facts et non depuis le service du cours ;
///  - échec : domaine injoignable, filtrage sortant, fichier supprimé.
///
/// Les trois retombent sur la même vignette, ce qui évite un trou dans la mise
/// en page. Le cache disque arrive en séance 8. D'ici là, seuls le cache
/// mémoire du framework (`ImageCache`) et, sur le web, celui du navigateur
/// évitent de retélécharger une photo.
class ProductImage extends StatelessWidget {
  const ProductImage({
    required this.imageUrl,
    required this.initial,
    required this.size,
    super.key,
  });

  final String? imageUrl;
  final String initial;
  final double size;

  @override
  Widget build(BuildContext context) {
    final placeholder = ProductImagePlaceholder(initial: initial, size: size);
    final url = imageUrl;
    if (url == null) {
      return placeholder;
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: Image.network(
        url,
        width: size,
        height: size,
        fit: BoxFit.cover,
        loadingBuilder: (context, child, progress) {
          if (progress == null) {
            return child;
          }
          return SizedBox(
            width: size,
            height: size,
            child: Center(
              child: SizedBox(
                width: size / 3,
                height: size / 3,
                child: const CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
          );
        },
        errorBuilder: (context, error, stackTrace) => placeholder,
      ),
    );
  }
}
