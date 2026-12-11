import GoogleMobileAds
import SwiftUI
import UIKit

/// A native ad styled like the app's cards. Takes no space until an ad has loaded.
struct NativeAdCard: View {
    let service: GoogleAdService
    let placement: String

    var body: some View {
        if let ad = service.nativeAds[placement] {
            NativeAdRepresentable(ad: ad)
                .padding(16)
                .background(RoundedRectangle(cornerRadius: 16).fill(Color(.secondarySystemGroupedBackground)))
        }
    }
}

private struct NativeAdRepresentable: UIViewRepresentable {
    let ad: NativeAd

    func makeUIView(context: Context) -> CardNativeAdView { CardNativeAdView() }

    func updateUIView(_ view: CardNativeAdView, context: Context) {
        view.configure(with: ad)
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: CardNativeAdView, context: Context) -> CGSize? {
        let width = proposal.width ?? 320
        let fitted = uiView.systemLayoutSizeFitting(
            CGSize(width: width, height: UIView.layoutFittingCompressedSize.height),
            withHorizontalFittingPriority: .required,
            verticalFittingPriority: .fittingSizeLevel
        )
        return CGSize(width: width, height: fitted.height)
    }
}

final class CardNativeAdView: NativeAdView {
    private let icon = UIImageView()
    private let headline = UILabel()
    private let badge = UILabel()
    private let advertiser = UILabel()
    private let bodyText = UILabel()
    private let media = MediaView()
    private let action = UIButton(configuration: .filled())
    private var mediaAspect: NSLayoutConstraint?
    private var pendingAd: NativeAd?
    private let stack = UIStackView()

    override init(frame: CGRect) {
        super.init(frame: frame)
        icon.layer.cornerRadius = 8
        icon.clipsToBounds = true
        icon.widthAnchor.constraint(equalToConstant: 40).isActive = true
        icon.heightAnchor.constraint(equalToConstant: 40).isActive = true

        headline.font = .preferredFont(forTextStyle: .subheadline).bold()
        headline.adjustsFontForContentSizeCategory = true
        headline.numberOfLines = 2

        badge.text = " 광고 "
        badge.font = .preferredFont(forTextStyle: .caption2)
        badge.textColor = .secondaryLabel
        badge.layer.borderColor = UIColor.tertiaryLabel.cgColor
        badge.layer.borderWidth = 1
        badge.layer.cornerRadius = 4
        badge.setContentHuggingPriority(.required, for: .horizontal)

        advertiser.font = .preferredFont(forTextStyle: .caption1)
        advertiser.textColor = .secondaryLabel

        bodyText.font = .preferredFont(forTextStyle: .footnote)
        bodyText.adjustsFontForContentSizeCategory = true
        bodyText.textColor = .secondaryLabel
        bodyText.numberOfLines = 2

        media.layer.cornerRadius = 10
        media.clipsToBounds = true
        media.contentMode = .scaleAspectFit
        media.heightAnchor.constraint(lessThanOrEqualToConstant: 180).isActive = true

        action.isUserInteractionEnabled = false

        let meta = UIStackView(arrangedSubviews: [badge, advertiser])
        meta.spacing = 6
        let titles = UIStackView(arrangedSubviews: [headline, meta])
        titles.axis = .vertical
        titles.alignment = .leading
        titles.spacing = 2
        let header = UIStackView(arrangedSubviews: [icon, titles])
        header.spacing = 12
        header.alignment = .center
        [header, bodyText, media, action].forEach(stack.addArrangedSubview)
        stack.axis = .vertical
        stack.spacing = 10
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: topAnchor),
            stack.leadingAnchor.constraint(equalTo: leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor),
            stack.bottomAnchor.constraint(equalTo: bottomAnchor),
        ])

        headlineView = headline
        mediaView = media
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func configure(with ad: NativeAd) {
        guard nativeAd !== ad, pendingAd !== ad else { return }
        headline.text = ad.headline
        advertiser.text = ad.advertiser
        advertiser.isHidden = ad.advertiser == nil
        bodyText.text = ad.body
        bodyText.isHidden = ad.body == nil
        icon.image = ad.icon?.image
        icon.isHidden = ad.icon == nil
        action.configuration?.title = ad.callToAction
        action.isHidden = ad.callToAction == nil

        media.mediaContent = ad.mediaContent
        let ratio = ad.mediaContent.aspectRatio > 0 ? ad.mediaContent.aspectRatio : 16.0 / 9.0
        mediaAspect?.isActive = false
        mediaAspect = media.heightAnchor.constraint(equalTo: media.widthAnchor, multiplier: 1 / ratio)
        mediaAspect?.priority = .defaultHigh
        mediaAspect?.isActive = true

        // Register only the assets this ad has; hidden views would sit outside the ad's bounds.
        advertiserView = ad.advertiser == nil ? nil : advertiser
        bodyView = ad.body == nil ? nil : bodyText
        iconView = ad.icon == nil ? nil : icon
        callToActionView = ad.callToAction == nil ? nil : action

        pendingAd = ad
        setNeedsLayout()
    }

    // Hand the ad to the SDK only once the assets have their final frames inside the card.
    override func layoutSubviews() {
        super.layoutSubviews()
        guard let ad = pendingAd, bounds.height > 0 else { return }
        stack.layoutIfNeeded()
        pendingAd = nil
        nativeAd = ad
    }
}

private extension UIFont {
    func bold() -> UIFont {
        guard let descriptor = fontDescriptor.withSymbolicTraits(.traitBold) else { return self }
        return UIFont(descriptor: descriptor, size: 0)
    }
}
