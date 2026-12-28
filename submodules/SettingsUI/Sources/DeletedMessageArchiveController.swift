import Foundation
import UIKit
import AccountContext
import Display
import ItemListUI
import SwiftSignalKit
import TelegramCore
import TelegramPresentationData

private final class AfterGramSettingsArguments {
    let updateRetention: (Bool) -> Void
    let updateLocalGifts: (Bool) -> Void

    init(updateRetention: @escaping (Bool) -> Void, updateLocalGifts: @escaping (Bool) -> Void) {
        self.updateRetention = updateRetention
        self.updateLocalGifts = updateLocalGifts
    }
}

private enum RetentionSettingsEntry: ItemListNodeEntry {
    case enabled(Bool, Bool)
    case info(Bool)
    case localGiftsEnabled(Bool, Bool)
    case localGiftsInfo(Bool)

    var section: ItemListSectionId {
        switch self {
        case .enabled, .info:
            return 0
        case .localGiftsEnabled, .localGiftsInfo:
            return 1
        }
    }
    var stableId: Int32 {
        switch self {
        case .enabled: return 0
        case .info: return 1
        case .localGiftsEnabled: return 2
        case .localGiftsInfo: return 3
        }
    }
    static func <(lhs: RetentionSettingsEntry, rhs: RetentionSettingsEntry) -> Bool { return lhs.stableId < rhs.stableId }

    func item(presentationData: ItemListPresentationData, arguments: Any) -> ListViewItem {
        let arguments = arguments as! AfterGramSettingsArguments
        switch self {
        case let .enabled(value, ru):
            return ItemListSwitchItem(presentationData: presentationData, title: ru ? "Сохранять удалённые сообщения" : "Keep Deleted Messages", value: value, sectionId: self.section, style: .blocks, updated: arguments.updateRetention)
        case let .info(ru):
            return ItemListTextItem(presentationData: presentationData, text: .plain(ru ? "Удалённые сообщения остаются в чате с прозрачностью 50% и значком корзины. Медиа из открытого чата заранее скачиваются и сохраняются отдельно от обычного кэша — это расходует трафик и память устройства. Для просмотра после удаления файл должен успеть загрузиться. Уже сохранённые сообщения можно удалить вручную. Отключение не удаляет накопленные копии." : "Deleted messages remain in the chat at 50% opacity with a trash icon. Media in an opened chat are downloaded ahead of time and stored outside the normal cache, using network data and device storage. Playback after deletion requires the file to finish downloading. You can manually delete retained messages. Disabling keeps existing copies."), sectionId: self.section)
        case let .localGiftsEnabled(value, ru):
            return ItemListSwitchItem(presentationData: presentationData, title: ru ? "Локальные подарки" : "Local Gifts", value: value, sectionId: self.section, style: .blocks, updated: arguments.updateLocalGifts)
        case let .localGiftsInfo(ru):
            return ItemListTextItem(presentationData: presentationData, text: .plain(ru ? "Когда включено, отправка подарка (в том числе NFT с рынка перепродажи) не уходит на сервер и не списывает звёзды. Вместо этого карточка подарка добавляется только в ваш чат на этом устройстве — её видно только вам, собеседник ничего не получает. Карточку можно открыть и закрепить как обычное сообщение." : "When enabled, sending a gift (including resale NFTs) is not sent to the server and spends no Stars. Instead the gift card is added only to your chat on this device — visible only to you, the recipient receives nothing. The card behaves like a normal message and can be pinned."), sectionId: self.section)
        }
    }
}

public func deletedMessageArchiveController(context: AccountContext) -> ViewController {
    let arguments = AfterGramSettingsArguments(updateRetention: { value in
        let _ = updateDeletedMessageRetentionSettings(postbox: context.account.postbox, enabled: value).start()
    }, updateLocalGifts: { value in
        let _ = updateAfterGramLocalGiftsSettings(postbox: context.account.postbox, enabled: value).start()
    })
    let signal = combineLatest(context.sharedContext.presentationData, deletedMessageRetentionSettings(postbox: context.account.postbox), afterGramLocalGiftsSettings(postbox: context.account.postbox))
    |> deliverOnMainQueue
    |> map { presentationData, settings, localGiftsSettings -> (ItemListControllerState, (ItemListNodeState, Any)) in
        let ru = presentationData.strings.baseLanguageCode.lowercased().hasPrefix("ru")
        let state = ItemListControllerState(presentationData: ItemListPresentationData(presentationData), title: .text("AfterGram"), leftNavigationButton: nil, rightNavigationButton: nil, backNavigationButton: ItemListBackButton(title: presentationData.strings.Common_Back))
        let entries: [RetentionSettingsEntry] = [
            .enabled(settings.enabled, ru),
            .info(ru),
            .localGiftsEnabled(localGiftsSettings.enabled, ru),
            .localGiftsInfo(ru)
        ]
        let list = ItemListNodeState(presentationData: ItemListPresentationData(presentationData), entries: entries, style: .blocks, animateChanges: false)
        return (state, (list, arguments))
    }
    return ItemListController(context: context, state: signal)
}
