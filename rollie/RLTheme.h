//
//  RLTheme.h
//  Rollie - QR scanning for the iOS 7 Camera
//
//  Every colour, font and glyph in Rollie is drawn from this file so the
//  scanner can match the stock iOS 7 camera chrome exactly.
//

#import <UIKit/UIKit.h>

#ifdef __cplusplus
extern "C" {
#endif

/* Colours ---------------------------------------------------------------- */

extern UIColor *RLColorRGBA(CGFloat r, CGFloat g, CGFloat b, CGFloat a);

/* The yellow the stock camera uses for the selected mode label. */
extern UIColor *RLAccentYellow(void);

/* iOS 7 tint blue. */
extern UIColor *RLSystemBlue(void);

/* Translucent black used by the camera's top-bar buttons. */
extern UIColor *RLControlFill(void);

/* Hairline used by the camera's top-bar buttons. */
extern UIColor *RLControlBorder(void);

/* Fonts ------------------------------------------------------------------ */

/* HelveticaNeue is the iOS 7 system font, so these give stock metrics. */
extern UIFont *RLFontRegular(CGFloat size);
extern UIFont *RLFontMedium(CGFloat size);
extern UIFont *RLFontBold(CGFloat size);

/* Glyphs -----------------------------------------------------------------
 *
 * Glyph names:
 *   bolt, bolt-off, bolt-auto, chevron-up, chevron-down, flip, grid, timer,
 *   qr, filters, download, copy, share, search, history, wifi, mail, phone,
 *   message, contact, package, maps, link, lock, check, close
 *
 * All glyphs are vector drawn at the requested size, so they stay sharp at
 * 2x on the iPhone 4S and need no image assets in the .deb.
 */

extern UIImage *RLGlyph(NSString *name, CGSize size, UIColor *color);

/* Convenience helpers ---------------------------------------------------- */

/* Truncates a string for one-line display, collapsing whitespace. */
extern NSString *RLShortenText(NSString *text, NSUInteger maxLength);

/* The display name of a file on disk. */
extern NSString *RLFileNameFromURL(NSURL *url, NSString *fallback);

/* A transient black toast on the key window ("Copied", "Saved", ...). */
extern void RLToast(NSString *message);

/* Rounded translucent capsule drawing shared by the camera pills. */
extern void RLDrawCapsule(CGRect rect, CGFloat radius, UIColor *fill, UIColor *border, CGFloat borderWidth);

#ifdef __cplusplus
}
#endif
