import SwiftUI
import UIKit

enum TVFocusCatalogScreen {
    case watchNow
    case library
    case playerLab
}

private struct TVFocusCatalogItem: Hashable {
    let id: String
    let title: String
    let subtitle: String
    let detail: String
    let artwork: ShowcaseArtworkStyle
}

@MainActor
struct TVFocusCatalogControllerView: UIViewControllerRepresentable {
    let screen: TVFocusCatalogScreen
    let onSelect: (String) -> Void
    var onBrowseLibrary: (() -> Void)?

    func makeUIViewController(context: Context) -> TVFocusCatalogViewController {
        TVFocusCatalogViewController(
            screen: screen,
            onSelect: onSelect,
            onBrowseLibrary: onBrowseLibrary
        )
    }

    func updateUIViewController(_ controller: TVFocusCatalogViewController, context: Context) {
        controller.onSelect = onSelect
        controller.onBrowseLibrary = onBrowseLibrary
    }
}

@MainActor
final class TVFocusCatalogViewController: UIViewController,
    UICollectionViewDataSource,
    UICollectionViewDelegate
{
    private enum Section: Int {
        case catalog
    }

    private let screen: TVFocusCatalogScreen
    var onSelect: (String) -> Void
    var onBrowseLibrary: (() -> Void)?

    private lazy var collectionView = UICollectionView(
        frame: .zero,
        collectionViewLayout: makeLayout()
    )
    private let itemSections: [[TVFocusCatalogItem]]
    private weak var headerView: TVFocusCatalogHeaderView?
    private var hasReceivedInitialFocus = false
    private var didRequestInitialFocus = false
    private weak var lastFocusedHeroButton: UIButton?
    private var isActivatingItem = false

    init(
        screen: TVFocusCatalogScreen,
        onSelect: @escaping (String) -> Void,
        onBrowseLibrary: (() -> Void)?
    ) {
        self.screen = screen
        self.onSelect = onSelect
        self.onBrowseLibrary = onBrowseLibrary
        self.itemSections = Self.items(for: screen)
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) is unsupported")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor(red: 0.018, green: 0.025, blue: 0.04, alpha: 1)
        collectionView.backgroundColor = .clear
        collectionView.contentInsetAdjustmentBehavior = .never
        collectionView.remembersLastFocusedIndexPath = true
        collectionView.allowsSelection = true
        collectionView.delegate = self
        collectionView.dataSource = self
        collectionView.showsVerticalScrollIndicator = false
        collectionView.showsHorizontalScrollIndicator = false
        collectionView.register(
            TVFocusPosterCell.self,
            forCellWithReuseIdentifier: TVFocusPosterCell.reuseIdentifier
        )
        collectionView.register(
            TVFocusCatalogHeaderView.self,
            forSupplementaryViewOfKind: UICollectionView.elementKindSectionHeader,
            withReuseIdentifier: TVFocusCatalogHeaderView.reuseIdentifier
        )
        collectionView.register(
            TVFocusShelfHeaderView.self,
            forSupplementaryViewOfKind: UICollectionView.elementKindSectionHeader,
            withReuseIdentifier: TVFocusShelfHeaderView.reuseIdentifier
        )
        view.addSubview(collectionView)
        collectionView.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            collectionView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            collectionView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            collectionView.topAnchor.constraint(equalTo: view.topAnchor),
            collectionView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
    }

    override var preferredFocusEnvironments: [UIFocusEnvironment] {
        if case .watchNow = screen {
            if let lastFocusedHeroButton {
                return [lastFocusedHeroButton]
            }
            if !hasReceivedInitialFocus, let header = headerView,
               !header.playButton.isHidden {
                return [header.playButton]
            }
        }
        return [collectionView]
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        requestInitialHeroFocusIfNeeded()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        requestInitialHeroFocusIfNeeded()
    }

    override func didUpdateFocus(
        in context: UIFocusUpdateContext,
        with coordinator: UIFocusAnimationCoordinator
    ) {
        super.didUpdateFocus(in: context, with: coordinator)
        let next = context.nextFocusedView
        let focusedHeroButton = [headerView?.playButton, headerView?.browseButton]
            .compactMap { $0 }
            .first { isDescendant(next, of: $0) }
        if let focusedHeroButton {
            lastFocusedHeroButton = focusedHeroButton
            hasReceivedInitialFocus = true
        }
        var focusedAncestor = next
        while let focusedView = focusedAncestor {
            if focusedView is UICollectionViewCell {
                lastFocusedHeroButton = nil
                hasReceivedInitialFocus = true
                break
            }
            focusedAncestor = focusedView.superview
        }
    }

    private func requestInitialHeroFocusIfNeeded() {
        guard case .watchNow = screen,
              !didRequestInitialFocus,
              !hasReceivedInitialFocus,
              let header = headerView,
              !header.playButton.isHidden,
              view.window != nil else { return }
        didRequestInitialFocus = true
        Task { @MainActor [weak self] in
            await Task.yield()
            guard let self, self.view.window != nil, !self.hasReceivedInitialFocus else { return }
            self.setNeedsFocusUpdate()
            self.updateFocusIfNeeded()
        }
    }

    func numberOfSections(in collectionView: UICollectionView) -> Int { itemSections.count }

    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        itemSections[section].count
    }

    func collectionView(_ collectionView: UICollectionView, canPerformPrimaryActionForItemAt indexPath: IndexPath) -> Bool {
        true
    }

    func collectionView(_ collectionView: UICollectionView, performPrimaryActionForItemAt indexPath: IndexPath) {
        activateItem(at: indexPath)
    }

    func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        activateItem(at: indexPath)
    }

    func collectionView(
        _ collectionView: UICollectionView,
        cellForItemAt indexPath: IndexPath
    ) -> UICollectionViewCell {
        let cell = collectionView.dequeueReusableCell(
            withReuseIdentifier: TVFocusPosterCell.reuseIdentifier,
            for: indexPath
        ) as! TVFocusPosterCell
        let item = itemSections[indexPath.section][indexPath.item]
        cell.configure(item)
        return cell
    }

    func collectionView(
        _ collectionView: UICollectionView,
        viewForSupplementaryElementOfKind kind: String,
        at indexPath: IndexPath
    ) -> UICollectionReusableView {
        if case .watchNow = screen, indexPath.section > 0 {
            let header = collectionView.dequeueReusableSupplementaryView(
                ofKind: kind,
                withReuseIdentifier: TVFocusShelfHeaderView.reuseIdentifier,
                for: indexPath
            ) as! TVFocusShelfHeaderView
            header.configure(title: "LIVE & SPECIAL FEATURES")
            return header
        }

        let header = collectionView.dequeueReusableSupplementaryView(
            ofKind: kind,
            withReuseIdentifier: TVFocusCatalogHeaderView.reuseIdentifier,
            for: indexPath
        ) as! TVFocusCatalogHeaderView
        headerView = header
        header.configure(
            screen: screen,
            onPlay: { [weak self] in self?.onSelect(ShowcaseVideo.featured.id) },
            onBrowse: { [weak self] in self?.onBrowseLibrary?() }
        )
        return header
    }

    private func activateItem(at indexPath: IndexPath) {
        guard itemSections.indices.contains(indexPath.section),
              itemSections[indexPath.section].indices.contains(indexPath.item) else { return }
        guard !isActivatingItem else { return }
        isActivatingItem = true
        onSelect(itemSections[indexPath.section][indexPath.item].id)
        DispatchQueue.main.async { [weak self] in
            self?.isActivatingItem = false
        }
    }

    private func isDescendant(_ candidate: UIView?, of ancestor: UIView) -> Bool {
        var current = candidate
        while let view = current {
            if view === ancestor { return true }
            current = view.superview
        }
        return false
    }

    private func makeLayout() -> UICollectionViewLayout {
        UICollectionViewCompositionalLayout { [weak self] sectionIndex, _ in
            self?.makeSectionLayout(sectionIndex)
        }
    }

    private func makeSectionLayout(_ sectionIndex: Int) -> NSCollectionLayoutSection {
        let headerHeight: CGFloat
        let itemSize: NSCollectionLayoutSize
        let groupSize: NSCollectionLayoutSize
        let horizontal: Bool

        switch screen {
        case .watchNow:
            headerHeight = sectionIndex == 0 ? 360 : 56
            itemSize = NSCollectionLayoutSize(
                widthDimension: .absolute(390),
                heightDimension: .absolute(219)
            )
            groupSize = NSCollectionLayoutSize(
                widthDimension: .absolute(390),
                heightDimension: .absolute(219)
            )
            horizontal = true

        case .library, .playerLab:
            headerHeight = 220
            itemSize = NSCollectionLayoutSize(
                widthDimension: .fractionalWidth(0.29),
                heightDimension: .fractionalHeight(1)
            )
            groupSize = NSCollectionLayoutSize(
                widthDimension: .fractionalWidth(1),
                heightDimension: .absolute(314)
            )
            horizontal = false
        }

        let item = NSCollectionLayoutItem(layoutSize: itemSize)
        let group = horizontal
            ? NSCollectionLayoutGroup.horizontal(layoutSize: groupSize, subitems: [item])
            : NSCollectionLayoutGroup.horizontal(layoutSize: groupSize, subitems: [item, item, item])
        if !horizontal {
            group.interItemSpacing = .fixed(44)
        }
        let section = NSCollectionLayoutSection(group: group)
        section.contentInsets = NSDirectionalEdgeInsets(
            top: screen.isWatchShelf && sectionIndex > 0 ? 4 : 12,
            leading: 56,
            bottom: screen.isWatchShelf ? 18 : 36,
            trailing: 56
        )
        section.interGroupSpacing = screen.isWatchShelf ? 24 : 48
        if horizontal {
            section.orthogonalScrollingBehavior = .continuousGroupLeadingBoundary
        }
        let headerSize = NSCollectionLayoutSize(
            widthDimension: .fractionalWidth(1),
            heightDimension: .absolute(headerHeight)
        )
        section.boundarySupplementaryItems = [
            NSCollectionLayoutBoundarySupplementaryItem(
                layoutSize: headerSize,
                elementKind: UICollectionView.elementKindSectionHeader,
                alignment: .top
            )
        ]
        return section
    }

    private static func items(for screen: TVFocusCatalogScreen) -> [[TVFocusCatalogItem]] {
        switch screen {
        case .watchNow:
            let all = ShowcaseVideo.catalog.map { video in
                TVFocusCatalogItem(
                    id: video.id,
                    title: video.title,
                    subtitle: video.subtitle,
                    detail: video.description,
                    artwork: video.artwork
                )
            }
            let secondary = Array(all.dropFirst(3)) + [
                TVFocusCatalogItem(
                    id: "browse-library",
                    title: "Browse Library",
                    subtitle: "ALL STREAMS",
                    detail: "Explore every playback sample in the library.",
                    artwork: .ocean
                )
            ]
            return [Array(all.prefix(3)), secondary]

        case .library:
            return [ShowcaseVideo.catalog.map { video in
                TVFocusCatalogItem(
                    id: video.id,
                    title: video.title,
                    subtitle: video.subtitle,
                    detail: video.description,
                    artwork: video.artwork
                )
            }]

        case .playerLab:
            return [[
                TVFocusCatalogItem(id: "custom", title: "Custom Player", subtitle: "PLAYER SURFACE", detail: "Custom video, transport, track selection, and diagnostics.", artwork: .ember),
                TVFocusCatalogItem(id: "avkit", title: "AVKit & PiP", subtitle: "SYSTEM PLAYER", detail: "Managed session, AVKit controls, and Picture in Picture.", artwork: .ocean),
                TVFocusCatalogItem(id: "live", title: "Live & DVR", subtitle: "LIVE PLAYBACK", detail: "Explore the seekable window and jump to the live edge.", artwork: .violet),
                TVFocusCatalogItem(id: "multiple", title: "Two Players", subtitle: "MULTI PLAYER", detail: "Two independent controllers and timelines side by side.", artwork: .ocean),
                TVFocusCatalogItem(id: "coverage", title: "Ads & Integration", subtitle: "INTEGRATION", detail: "Review the ad paths and host app requirements.", artwork: .ember)
            ]]
        }
    }
}

private extension TVFocusCatalogScreen {
    var isWatchShelf: Bool {
        if case .watchNow = self { return true }
        return false
    }
}

@MainActor
private final class TVFocusShelfHeaderView: UICollectionReusableView {
    static let reuseIdentifier = "TVFocusShelfHeaderView"

    private let titleLabel = UILabel()

    override init(frame: CGRect) {
        super.init(frame: frame)
        titleLabel.font = .systemFont(ofSize: 22, weight: .bold)
        titleLabel.textColor = UIColor.white.withAlphaComponent(0.9)
        titleLabel.accessibilityTraits = .header
        addSubview(titleLabel)
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            titleLabel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 56),
            titleLabel.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -56),
            titleLabel.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -4)
        ])
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) is unsupported")
    }

    func configure(title: String) {
        titleLabel.text = title
    }
}

@MainActor
private final class TVFocusCatalogHeaderView: UICollectionReusableView {
    static let reuseIdentifier = "TVFocusCatalogHeaderView"

    let playButton = UIButton(type: .system)
    let browseButton = UIButton(type: .system)

    private let kickerLabel = UILabel()
    private let titleLabel = UILabel()
    private let detailLabel = UILabel()
    private let shelfLabel = UILabel()
    private let artView = UIImageView()
    private let gradient = CAGradientLayer()
    private let bottomGradient = CAGradientLayer()
    private let contentStack = UIStackView()
    private let buttonStack = UIStackView()
    var onPlay: (() -> Void)?
    var onBrowse: (() -> Void)?

    override init(frame: CGRect) {
        super.init(frame: frame)
        configureView()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) is unsupported")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        gradient.frame = artView.bounds
        bottomGradient.frame = bounds
    }

    func configure(
        screen: TVFocusCatalogScreen,
        onPlay: @escaping () -> Void,
        onBrowse: @escaping () -> Void
    ) {
        self.onPlay = onPlay
        self.onBrowse = onBrowse
        switch screen {
        case .watchNow:
            kickerLabel.text = "STREAMKIT · FEATURED SAMPLE"
            titleLabel.text = ShowcaseVideo.featured.title
            detailLabel.text = "Adaptive HLS playback, presented with Apple’s native player controls."
            shelfLabel.text = "FEATURED SAMPLES"
            playButton.isHidden = false
            browseButton.isHidden = false
            artView.image = TVFocusArtwork.image(style: ShowcaseVideo.featured.artwork, size: CGSize(width: 1920, height: 1080))

        case .library:
            kickerLabel.text = "STREAMKIT LIBRARY"
            titleLabel.text = "Find your next stream."
            detailLabel.text = "Five playback paths, from adaptive HLS to live and interstitials."
            shelfLabel.text = "ALL SAMPLE STREAMS"
            artView.image = TVFocusArtwork.image(style: .ocean, size: CGSize(width: 1920, height: 1080))
            playButton.isHidden = true
            browseButton.isHidden = true

        case .playerLab:
            kickerLabel.text = "STREAMKIT · tvOS 18"
            titleLabel.text = "Player Lab"
            detailLabel.text = "A hands-on tour of StreamKit playback surfaces and integrations."
            shelfLabel.text = "PLAYER SURFACES"
            artView.image = TVFocusArtwork.image(style: .ember, size: CGSize(width: 1920, height: 1080))
            playButton.isHidden = true
            browseButton.isHidden = true
        }
        setNeedsLayout()
    }

    private func configureView() {
        backgroundColor = .clear
        artView.contentMode = .scaleAspectFill
        artView.clipsToBounds = true
        addSubview(artView)
        artView.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            artView.leadingAnchor.constraint(equalTo: leadingAnchor),
            artView.trailingAnchor.constraint(equalTo: trailingAnchor),
            artView.topAnchor.constraint(equalTo: topAnchor),
            artView.bottomAnchor.constraint(equalTo: bottomAnchor)
        ])
        gradient.colors = [
            UIColor.black.withAlphaComponent(0.85).cgColor,
            UIColor.black.withAlphaComponent(0.42).cgColor,
            UIColor.black.withAlphaComponent(0.08).cgColor
        ]
        gradient.startPoint = CGPoint(x: 0, y: 0.5)
        gradient.endPoint = CGPoint(x: 1, y: 0.5)
        artView.layer.addSublayer(gradient)
        bottomGradient.colors = [
            UIColor.clear.cgColor,
            UIColor.black.withAlphaComponent(0.58).cgColor
        ]
        bottomGradient.locations = [0.35, 1]
        bottomGradient.startPoint = CGPoint(x: 0.5, y: 0)
        bottomGradient.endPoint = CGPoint(x: 0.5, y: 1)
        layer.addSublayer(bottomGradient)

        contentStack.axis = .vertical
        contentStack.alignment = .leading
        contentStack.spacing = 16
        addSubview(contentStack)
        contentStack.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            contentStack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 64),
            contentStack.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -80),
        contentStack.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -58)
        ])

        kickerLabel.font = .systemFont(ofSize: 15, weight: .bold)
        kickerLabel.textColor = TVFocusArtwork.accent
        kickerLabel.setContentCompressionResistancePriority(.required, for: .vertical)
        titleLabel.font = UIFont.systemFont(ofSize: 58, weight: .bold)
        titleLabel.textColor = .white
        detailLabel.font = .systemFont(ofSize: 21, weight: .regular)
        detailLabel.textColor = UIColor.white.withAlphaComponent(0.78)
        detailLabel.numberOfLines = 2
        detailLabel.widthAnchor.constraint(lessThanOrEqualToConstant: 700).isActive = true
        shelfLabel.font = .systemFont(ofSize: 22, weight: .bold)
        shelfLabel.textColor = UIColor.white.withAlphaComponent(0.9)
        shelfLabel.accessibilityTraits = .header
        addSubview(shelfLabel)
        shelfLabel.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            shelfLabel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 64),
            shelfLabel.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -12)
        ])
        contentStack.addArrangedSubview(kickerLabel)
        contentStack.addArrangedSubview(titleLabel)
        contentStack.addArrangedSubview(detailLabel)

        buttonStack.axis = .horizontal
        buttonStack.spacing = 22
        buttonStack.alignment = .center
        buttonStack.addArrangedSubview(playButton)
        buttonStack.addArrangedSubview(browseButton)
        contentStack.addArrangedSubview(buttonStack)

        configureButton(playButton, title: "Play", symbol: "play.fill", primary: true)
        configureButton(browseButton, title: "Browse Library", symbol: "square.grid.3x2.fill", primary: false)
    }

    private func configureButton(_ button: UIButton, title: String, symbol: String, primary: Bool) {
        var configuration = UIButton.Configuration.filled()
        configuration.title = title
        configuration.image = UIImage(systemName: symbol)
        configuration.imagePadding = 12
        configuration.contentInsets = NSDirectionalEdgeInsets(top: 16, leading: 28, bottom: 16, trailing: 28)
        configuration.cornerStyle = .capsule
        configuration.baseBackgroundColor = UIColor.white.withAlphaComponent(0.14)
        configuration.baseForegroundColor = .white
        button.configuration = configuration
        button.configurationUpdateHandler = { button in
            var updated = button.configuration
            if button.isFocused {
                updated?.baseBackgroundColor = UIColor.white.withAlphaComponent(0.3)
                updated?.baseForegroundColor = .white
            } else {
                updated?.baseBackgroundColor = UIColor.white.withAlphaComponent(0.14)
                updated?.baseForegroundColor = .white
            }
            button.configuration = updated
        }
        button.titleLabel?.font = .systemFont(ofSize: 18, weight: .semibold)
        button.accessibilityIdentifier = primary ? "watch-now.play" : "watch-now.browse"
        button.addTarget(
            self,
            action: primary ? #selector(playTapped) : #selector(browseTapped),
            for: .primaryActionTriggered
        )
    }

    @objc private func playTapped() { onPlay?() }

    @objc private func browseTapped() { onBrowse?() }

}

@MainActor
private final class TVFocusPosterCell: UICollectionViewCell {
    static let reuseIdentifier = "TVFocusPosterCell"
    private let artworkView = UIImageView()
    private let artworkGradient = CAGradientLayer()
    private let titleLabel = UILabel()
    private let subtitleLabel = UILabel()
    private let contentStack = UIStackView()

    override var canBecomeFocused: Bool { true }

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = true
        accessibilityTraits = .button
        contentView.layer.shadowColor = UIColor.black.cgColor
        contentView.layer.shadowRadius = 16
        contentView.layer.shadowOffset = CGSize(width: 0, height: 8)
        contentView.layer.shadowOpacity = 0
        contentView.clipsToBounds = false

        artworkView.contentMode = .scaleAspectFill
        artworkView.clipsToBounds = true
        artworkView.layer.cornerRadius = 12
        artworkView.layer.borderWidth = 0
        artworkView.layer.borderColor = UIColor.white.cgColor
        contentView.addSubview(artworkView)
        artworkView.translatesAutoresizingMaskIntoConstraints = false

        artworkGradient.colors = [
            UIColor.clear.cgColor,
            UIColor.black.withAlphaComponent(0.22).cgColor,
            UIColor.black.withAlphaComponent(0.82).cgColor
        ]
        artworkGradient.locations = [0, 0.42, 1]
        artworkGradient.startPoint = CGPoint(x: 0.5, y: 0)
        artworkGradient.endPoint = CGPoint(x: 0.5, y: 1)
        artworkView.layer.addSublayer(artworkGradient)

        contentStack.axis = .vertical
        contentStack.alignment = .leading
        contentStack.spacing = 4
        contentStack.isUserInteractionEnabled = false
        artworkView.addSubview(contentStack)
        contentStack.translatesAutoresizingMaskIntoConstraints = false
        titleLabel.font = .systemFont(ofSize: 26, weight: .semibold)
        titleLabel.textColor = .white
        titleLabel.numberOfLines = 1
        titleLabel.adjustsFontSizeToFitWidth = true
        titleLabel.minimumScaleFactor = 0.82
        subtitleLabel.font = .systemFont(ofSize: 16, weight: .bold)
        subtitleLabel.textColor = UIColor.white.withAlphaComponent(0.82)
        subtitleLabel.numberOfLines = 1
        subtitleLabel.lineBreakMode = .byTruncatingTail
        contentStack.addArrangedSubview(titleLabel)
        contentStack.addArrangedSubview(subtitleLabel)
        NSLayoutConstraint.activate([
            artworkView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            artworkView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
            artworkView.topAnchor.constraint(equalTo: contentView.topAnchor),
            artworkView.bottomAnchor.constraint(equalTo: contentView.bottomAnchor),
            contentStack.leadingAnchor.constraint(equalTo: artworkView.leadingAnchor, constant: 18),
            contentStack.trailingAnchor.constraint(equalTo: artworkView.trailingAnchor, constant: -18),
            contentStack.bottomAnchor.constraint(equalTo: artworkView.bottomAnchor, constant: -17)
        ])
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) is unsupported")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        artworkGradient.frame = artworkView.bounds
        contentView.layer.shadowPath = UIBezierPath(
            roundedRect: contentView.bounds,
            cornerRadius: 12
        ).cgPath
    }

    override func didUpdateFocus(
        in context: UIFocusUpdateContext,
        with coordinator: UIFocusAnimationCoordinator
    ) {
        super.didUpdateFocus(in: context, with: coordinator)
        let isNextFocusInsideCell = isDescendant(context.nextFocusedView)
        coordinator.addCoordinatedAnimations {
            self.artworkView.layer.borderWidth = isNextFocusInsideCell ? 4 : 0
            self.contentView.layer.shadowOpacity = isNextFocusInsideCell ? 0.42 : 0
            self.transform = isNextFocusInsideCell
                ? CGAffineTransform(scaleX: 1.045, y: 1.045)
                : .identity
        }
    }

    func configure(_ item: TVFocusCatalogItem) {
        titleLabel.text = item.title
        subtitleLabel.text = item.subtitle.uppercased()
        artworkView.image = TVFocusArtwork.image(style: item.artwork, size: CGSize(width: 780, height: 438))
        accessibilityLabel = "\(item.title), \(item.subtitle). \(item.detail)"
    }

    private func isDescendant(_ candidate: UIView?) -> Bool {
        var current = candidate
        while let view = current {
            if view === self { return true }
            current = view.superview
        }
        return false
    }
}

private enum TVFocusArtwork {
    static let accent = UIColor.white

    static func image(style: ShowcaseArtworkStyle, size: CGSize) -> UIImage {
        UIGraphicsImageRenderer(size: size).image { renderer in
            let colors = style.uiColors.map(\.cgColor) as CFArray
            let gradient = CGGradient(
                colorsSpace: CGColorSpaceCreateDeviceRGB(),
                colors: colors,
                locations: nil
            )!
            renderer.cgContext.drawLinearGradient(
                gradient,
                start: .zero,
                end: CGPoint(x: size.width, y: size.height),
                options: []
            )
            drawAmbientLight(in: renderer.cgContext, size: size, color: style.uiColors[0])
        }
    }

    private static func drawAmbientLight(in context: CGContext, size: CGSize, color: UIColor) {
        let center = CGPoint(x: size.width * 0.76, y: size.height * 0.32)
        let radius = max(size.width, size.height) * 0.62
        let colors = [color.withAlphaComponent(0.44).cgColor, color.withAlphaComponent(0).cgColor] as CFArray
        guard let glow = CGGradient(
            colorsSpace: CGColorSpaceCreateDeviceRGB(),
            colors: colors,
            locations: [0, 1]
        ) else { return }
        context.drawRadialGradient(
            glow,
            startCenter: center,
            startRadius: 0,
            endCenter: center,
            endRadius: radius,
            options: [.drawsAfterEndLocation]
        )
    }
}

private extension ShowcaseArtworkStyle {
    var uiColors: [UIColor] {
        switch self {
        case .ember:
            [UIColor(red: 0.78, green: 0.25, blue: 0.12, alpha: 1), UIColor(red: 0.24, green: 0.08, blue: 0.15, alpha: 1)]
        case .ocean:
            [UIColor(red: 0.08, green: 0.42, blue: 0.55, alpha: 1), UIColor(red: 0.035, green: 0.09, blue: 0.16, alpha: 1)]
        case .violet:
            [UIColor(red: 0.38, green: 0.24, blue: 0.53, alpha: 1), UIColor(red: 0.13, green: 0.08, blue: 0.23, alpha: 1)]
        }
    }
}
