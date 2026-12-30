import Foundation
func pulse(_ t: Double, _ mode: Int) -> (Double, Double, Double) {
    switch mode {
    case 0:
        return (0, 0, 0)
    case 1:
        let l = 0.5 + 0.5 * sin(t * 2.0)
        let y = 0.8 * sin(t * 1.2)
        return (l, y, t * 0.35)
    case 2:
        let l = min(1.0, max(0.0, 1.2 * abs(sin(t * 3.0))))
        let y = 0.4 * sin(t * 0.9)
        return (l, y, -t * 0.45)
    case 3:
        let l = 0.55 + 0.25 * sin(t * 28.0)
        let y = 0.06 * sin(t * 35.0) + 0.05 * sin(t * 19.0)
        return (l, y, t * 1.1)
    default:
        return (0, 0, 0)
    }
}
