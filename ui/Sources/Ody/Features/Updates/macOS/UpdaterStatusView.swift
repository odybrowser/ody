import AppKit

@MainActor
final class UpdaterStatusView: UpdaterContentView {
    private let busyBar = NSProgressIndicator()
    private let amountBar = NSProgressIndicator()
    private(set) lazy var statusTextField = label(font: .systemFont(ofSize: 13), color: Self.secondaryTextColor)

    var progress: (value: Double, max: Double)? {
        didSet {
            busyBar.isHidden = progress != nil
            amountBar.isHidden = progress == nil
            amountBar.maxValue = progress?.max ?? 0
            amountBar.doubleValue = progress?.value ?? 0
        }
    }

    override init() {
        super.init()
        busyBar.style = .bar
        busyBar.isIndeterminate = true
        busyBar.usesThreadedAnimation = true
        busyBar.startAnimation(nil)
        amountBar.style = .bar
        amountBar.isIndeterminate = false
        amountBar.isHidden = true
        add(busyBar)
        add(amountBar)
        NSLayoutConstraint.activate([
            statusTextField.topAnchor.constraint(equalTo: imageView.bottomAnchor, constant: 30),
            statusTextField.leadingAnchor.constraint(equalTo: leadingAnchor),
            statusTextField.trailingAnchor.constraint(equalTo: trailingAnchor),
            busyBar.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 32),
            busyBar.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -32),
            busyBar.topAnchor.constraint(equalTo: statusTextField.bottomAnchor, constant: 12),
            amountBar.leadingAnchor.constraint(equalTo: busyBar.leadingAnchor),
            amountBar.trailingAnchor.constraint(equalTo: busyBar.trailingAnchor),
            amountBar.topAnchor.constraint(equalTo: busyBar.topAnchor),
            actionButton.topAnchor.constraint(equalTo: busyBar.bottomAnchor, constant: 44),
        ])
    }
}
