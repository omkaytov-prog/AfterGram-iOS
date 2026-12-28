import Foundation
import UIKit
import AsyncDisplayKit
import AccountContext
import Display
import TelegramPresentationData

private enum StudioAccent: String, CaseIterable {
    case ocean, violet, forest

    var title: String {
        switch self {
        case .ocean: return "Океан"
        case .violet: return "Фиолетовый"
        case .forest: return "Лес"
        }
    }

    var color: UIColor {
        switch self {
        case .ocean: return UIColor(red: 0.05, green: 0.38, blue: 0.68, alpha: 1)
        case .violet: return UIColor(red: 0.42, green: 0.24, blue: 0.72, alpha: 1)
        case .forest: return UIColor(red: 0.07, green: 0.42, blue: 0.31, alpha: 1)
        }
    }
}

private final class StudioGradientView: UIView {
    override class var layerClass: AnyClass { CAGradientLayer.self }
    var gradient: CAGradientLayer { self.layer as! CAGradientLayer }
}

final class AfterGramStudioController: ViewController {
    private enum Page {
        case home, appearance, lessons, lesson(Int)
    }

    private struct Lesson {
        let title: String
        let body: String
        let question: String
        let answers: [String]
        let correct: Int
    }

    private static let lessons: [Lesson] = [
        Lesson(title: "Настройки плагина", body: "Метод create_settings возвращает строки настроек. Header добавляет заголовок, а Input создаёт поле ввода.", question: "Что создаёт поле ввода?", answers: ["Header", "Input", "Divider"], correct: 1),
        Lesson(title: "Сохранение", body: "get_setting читает значение по ключу. set_setting сохраняет значение в настройках плагина.", question: "Как сохранить значение?", answers: ["set_setting", "get_setting", "Header"], correct: 0),
        Lesson(title: "Диалоги", body: "AlertDialogBuilder задаёт содержимое диалога. Метод show показывает созданный диалог.", question: "Как открыть диалог?", answers: ["set_title", "set_message", "show"], correct: 2),
        Lesson(title: "Переносимый интерфейс", body: "TextView и EditText описывают элементы формы. Клиент отображает поддерживаемые элементы средствами iOS.", question: "Что поддерживает переносимая форма?", answers: ["Любой Android-экран", "TextView и EditText", "Любой Java-класс"], correct: 1)
    ]

    private let context: AccountContext
    private let page: Page
    private let openPlugins: () -> Void
    private let scroll = UIScrollView()
    private let stack = UIStackView()

    init(context: AccountContext, openPlugins: @escaping () -> Void) {
        self.context = context
        self.page = .home
        self.openPlugins = openPlugins
        let presentation = context.sharedContext.currentPresentationData.with { $0 }
        super.init(navigationBarPresentationData: NavigationBarPresentationData(presentationData: presentation))
        self.title = "AfterGram Studio"
    }

    private init(context: AccountContext, page: Page, openPlugins: @escaping () -> Void) {
        self.context = context
        self.page = page
        self.openPlugins = openPlugins
        let presentation = context.sharedContext.currentPresentationData.with { $0 }
        super.init(navigationBarPresentationData: NavigationBarPresentationData(presentationData: presentation))
        switch page {
        case .home: self.title = "AfterGram Studio"
        case .appearance: self.title = "Оформление"
        case .lessons: self.title = "Обучение"
        case let .lesson(index): self.title = Self.lessons[index].title
        }
    }

    required init(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func loadDisplayNode() {
        self.displayNode = ASDisplayNode()
        self.displayNode.view.addSubview(self.scroll)
        self.stack.axis = .vertical
        self.stack.spacing = 12
        self.stack.translatesAutoresizingMaskIntoConstraints = false
        self.scroll.addSubview(self.stack)
        NSLayoutConstraint.activate([
            self.stack.topAnchor.constraint(equalTo: self.scroll.contentLayoutGuide.topAnchor, constant: 18),
            self.stack.bottomAnchor.constraint(equalTo: self.scroll.contentLayoutGuide.bottomAnchor, constant: -24),
            self.stack.leadingAnchor.constraint(equalTo: self.scroll.contentLayoutGuide.leadingAnchor, constant: 16),
            self.stack.trailingAnchor.constraint(equalTo: self.scroll.contentLayoutGuide.trailingAnchor, constant: -16),
            self.stack.widthAnchor.constraint(equalTo: self.scroll.frameLayoutGuide.widthAnchor, constant: -32)
        ])
        self.render()
        self.displayNodeDidLoad()
    }

    override func containerLayoutUpdated(_ layout: ContainerViewLayout, transition: ContainedViewLayoutTransition) {
        super.containerLayoutUpdated(layout, transition: transition)
        let top = self.navigationLayout(layout: layout).navigationFrame.maxY
        transition.updateFrame(view: self.scroll, frame: CGRect(x: 0, y: top, width: layout.size.width, height: max(0, layout.size.height - top)))
        self.scroll.contentInset.bottom = layout.intrinsicInsets.bottom
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        self.render()
    }

    private var accent: StudioAccent {
        StudioAccent(rawValue: UserDefaults.standard.string(forKey: "aftergram.studio.accent") ?? "") ?? .ocean
    }

    private func completed(_ index: Int) -> Bool {
        UserDefaults.standard.bool(forKey: "aftergram.studio.lesson.\(index)")
    }

    private func open(_ page: Page) {
        let controller = AfterGramStudioController(context: self.context, page: page, openPlugins: self.openPlugins)
        self.navigationController?.pushViewController(controller, animated: !UIAccessibility.isReduceMotionEnabled)
    }

    private func label(_ text: String, style: UIFont.TextStyle, color: UIColor) -> UILabel {
        let label = UILabel()
        label.text = text
        label.font = UIFont.preferredFont(forTextStyle: style)
        label.adjustsFontForContentSizeCategory = true
        label.textColor = color
        label.numberOfLines = 0
        return label
    }

    private func addCard(title: String, detail: String, action: (() -> Void)? = nil) {
        let theme = self.context.sharedContext.currentPresentationData.with { $0 }.theme
        let card = UIControl()
        card.backgroundColor = theme.list.itemBlocksBackgroundColor
        card.layer.cornerRadius = 16
        let content = UIStackView(arrangedSubviews: [
            self.label(title, style: .headline, color: theme.list.itemPrimaryTextColor),
            self.label(detail, style: .subheadline, color: theme.list.itemSecondaryTextColor)
        ])
        content.axis = .vertical
        content.spacing = 5
        content.isUserInteractionEnabled = false
        content.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(content)
        NSLayoutConstraint.activate([
            content.topAnchor.constraint(equalTo: card.topAnchor, constant: 14),
            content.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -14),
            content.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 16),
            content.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -16)
        ])
        if let action {
            card.accessibilityTraits = .button
            card.accessibilityLabel = title
            card.accessibilityHint = detail
            card.addAction(UIAction { _ in action() }, for: .touchUpInside)
        } else {
            card.isUserInteractionEnabled = false
        }
        self.stack.addArrangedSubview(card)
    }

    private func render() {
        for view in self.stack.arrangedSubviews {
            self.stack.removeArrangedSubview(view)
            view.removeFromSuperview()
        }
        let theme = self.context.sharedContext.currentPresentationData.with { $0 }.theme
        self.displayNode.view.backgroundColor = theme.list.blocksBackgroundColor
        self.scroll.backgroundColor = theme.list.blocksBackgroundColor
        switch self.page {
        case .home:
            let hero = StudioGradientView()
            hero.gradient.colors = [self.accent.color.cgColor, UIColor(red: 0.12, green: 0.15, blue: 0.30, alpha: 1).cgColor]
            hero.gradient.startPoint = CGPoint(x: 0, y: 0)
            hero.gradient.endPoint = CGPoint(x: 1, y: 1)
            hero.layer.cornerRadius = 22
            hero.clipsToBounds = true
            let title = self.label("AfterGram Studio", style: .title1, color: .white)
            let subtitle = self.label("Настройки и обучение", style: .subheadline, color: .white)
            let content = UIStackView(arrangedSubviews: [title, subtitle])
            content.axis = .vertical
            content.spacing = 6
            content.translatesAutoresizingMaskIntoConstraints = false
            hero.addSubview(content)
            NSLayoutConstraint.activate([
                content.topAnchor.constraint(equalTo: hero.topAnchor, constant: 24),
                content.bottomAnchor.constraint(equalTo: hero.bottomAnchor, constant: -24),
                content.leadingAnchor.constraint(equalTo: hero.leadingAnchor, constant: 20),
                content.trailingAnchor.constraint(equalTo: hero.trailingAnchor, constant: -20)
            ])
            self.stack.addArrangedSubview(hero)
            self.addCard(title: "Оформление", detail: "Цвет интерфейса Studio: \(self.accent.title)") { [weak self] in self?.open(.appearance) }
            let count = Self.lessons.indices.filter { self.completed($0) }.count
            self.addCard(title: "Обучение", detail: "Пройдено \(count) из \(Self.lessons.count) уроков") { [weak self] in self?.open(.lessons) }
            self.addCard(title: "Плагины", detail: "Вернуться к управлению установленными плагинами") { [weak self] in self?.openPlugins() }
        case .appearance:
            for choice in StudioAccent.allCases {
                let selected = choice == self.accent
                self.addCard(title: choice.title, detail: selected ? "Выбрано" : "Выбрать цвет Studio") { [weak self] in
                    UserDefaults.standard.set(choice.rawValue, forKey: "aftergram.studio.accent")
                    self?.render()
                }
            }
        case .lessons:
            for (index, lesson) in Self.lessons.enumerated() {
                self.addCard(title: lesson.title, detail: self.completed(index) ? "Пройдено" : "Открыть урок") { [weak self] in self?.open(.lesson(index)) }
            }
        case let .lesson(index):
            let lesson = Self.lessons[index]
            self.addCard(title: lesson.title, detail: lesson.body)
            self.addCard(title: "Проверить знания", detail: lesson.question) { [weak self] in self?.quiz(index) }
            self.addCard(title: "Статус", detail: self.completed(index) ? "Пройдено" : "Ещё не пройдено")
        }
    }

    private func quiz(_ index: Int) {
        let lesson = Self.lessons[index]
        let alert = UIAlertController(title: lesson.question, message: nil, preferredStyle: .alert)
        for (answerIndex, answer) in lesson.answers.enumerated() {
            alert.addAction(UIAlertAction(title: answer, style: .default) { [weak self] _ in
                if answerIndex == lesson.correct {
                    UserDefaults.standard.set(true, forKey: "aftergram.studio.lesson.\(index)")
                    self?.render()
                    UIAccessibility.post(notification: .announcement, argument: "Урок пройден")
                } else {
                    UIAccessibility.post(notification: .announcement, argument: "Попробуйте ещё раз")
                    DispatchQueue.main.async { [weak self] in
                        guard let self, self.viewIfLoaded?.window != nil, self.presentedViewController == nil else { return }
                        let feedback = UIAlertController(title: "Попробуйте ещё раз", message: nil, preferredStyle: .alert)
                        feedback.addAction(UIAlertAction(title: "ОК", style: .default))
                        self.present(feedback, animated: true)
                    }
                }
            })
        }
        alert.addAction(UIAlertAction(title: "Закрыть", style: .cancel))
        self.present(alert, animated: true)
    }
}
