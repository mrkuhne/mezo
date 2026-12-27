import BoopCore
import BoopDesign
import SwiftUI

// The meal moment's sheet (mezo-r36n9.240, spec §5.2–5.3; Kaja look since mezo-r36n9.298): Boop's score on the Kaja
// dial between the fork and the knife, five drawn stars, the verdict and the four values on glass, over the page he was on. One pass of 1 s after the
// sheet lands; a tap settles it; Reduce Motion shows the end at once. One light haptic.

extension MealResult {
    /// The one word under the points, in both looks.
    var word: String {
        switch stars { case 5: "kiváló"; case 4: "erős"; case 3: "rendben"; case 2: "elmegy"; default: "rögzítve" }
    }
}
