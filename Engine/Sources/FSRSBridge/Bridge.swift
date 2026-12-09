// The swift-fsrs module and its main class are both named FSRS, and its Card type
// clashes with ours. This tiny module gives its types unambiguous names.
import FSRS

public typealias FSRSCard = Card
public typealias FSRSCardState = CardState
public typealias FSRSRating = Rating
public typealias FSRSEngine = FSRS
public typealias FSRSParams = FSRSParameters
public typealias FSRSDefaultValues = FSRSDefaults
