import Foundation
import Postbox
import SwiftSignalKit

// AfterGram: local-only gifts.
//
// When enabled, "sending" a star gift does not hit the network and spends
// nothing. Instead a native star-gift service message is inserted straight
// into the local chat history, so the real Telegram gift card is rendered by
// the stock renderer — visible only on this device. Nothing is sent to the
// recipient and no Stars are charged.

public struct AfterGramLocalGiftsSettings: Codable, Equatable {
    public var enabled: Bool

    public init(enabled: Bool) {
        self.enabled = enabled
    }

    public static let defaultValue = AfterGramLocalGiftsSettings(enabled: false)
}

public let afterGramLocalGiftsKey = applicationSpecificPreferencesKey(0x414C4731)

public func afterGramLocalGiftsSettings(postbox: Postbox) -> Signal<AfterGramLocalGiftsSettings, NoError> {
    return postbox.preferencesView(keys: [afterGramLocalGiftsKey])
    |> map { view in
        return view.values[afterGramLocalGiftsKey]?.get(AfterGramLocalGiftsSettings.self) ?? .defaultValue
    }
}

public func afterGramLocalGiftsEnabled(postbox: Postbox) -> Signal<Bool, NoError> {
    return afterGramLocalGiftsSettings(postbox: postbox)
    |> map { $0.enabled }
    |> take(1)
}

public func updateAfterGramLocalGiftsSettings(postbox: Postbox, enabled: Bool) -> Signal<Never, NoError> {
    return postbox.transaction { transaction -> Void in
        transaction.setPreferencesEntry(key: afterGramLocalGiftsKey, value: PreferencesEntry(AfterGramLocalGiftsSettings(enabled: enabled)))
    }
    |> ignoreValues
}

/// Build the native star-gift action for a selected gift.
private func afterGramGiftAction(gift: StarGift, accountPeerId: PeerId, toPeerId: PeerId, text: String?, entities: [MessageTextEntity]?) -> TelegramMediaActionType {
    switch gift {
    case .generic:
        return .starGift(gift: gift, convertStars: nil, text: text, entities: entities, nameHidden: false, savedToProfile: true, converted: false, upgraded: false, canUpgrade: false, upgradeStars: nil, isRefunded: false, isPrepaidUpgrade: false, upgradeMessageId: nil, peerId: nil, senderId: accountPeerId, savedId: nil, prepaidUpgradeHash: nil, giftMessageId: nil, upgradeSeparate: false, isAuctionAcquired: false, toPeerId: toPeerId, number: nil)
    case .unique:
        return .starGiftUnique(gift: gift, isUpgrade: false, isTransferred: false, savedToProfile: true, canExportDate: nil, transferStars: nil, isRefunded: false, isPrepaidUpgrade: false, peerId: nil, senderId: accountPeerId, savedId: nil, resaleAmount: nil, canTransferDate: nil, canResaleDate: nil, dropOriginalDetailsStars: nil, assigned: false, fromOffer: false, canCraftAt: nil, isCrafted: false, text: text, entities: entities, nameHidden: false)
    }
}

/// Insert a local-only star-gift service message into `peerId`'s chat history.
/// Returns the local message id, or nil if the peer is unknown.
public func afterGramInsertLocalGift(account: Account, peerId: PeerId, gift: StarGift, text: String?, entities: [MessageTextEntity]?) -> Signal<MessageId?, NoError> {
    return account.postbox.transaction { transaction -> MessageId? in
        guard transaction.getPeer(peerId) != nil else {
            return nil
        }
        let accountPeerId = account.peerId
        let trimmedText = text?.isEmpty == true ? nil : text
        let usedEntities = (entities?.isEmpty == true) ? nil : entities
        let actionType = afterGramGiftAction(gift: gift, accountPeerId: accountPeerId, toPeerId: peerId, text: trimmedText, entities: usedEntities)

        var attributes: [MessageAttribute] = []
        if let usedEntities {
            attributes.append(TextEntitiesMessageAttribute(entities: usedEntities))
        }

        let media: [Media] = [TelegramMediaAction(action: actionType)]
        let localId = generateEphemeralLocalMessageId(peerId: peerId, transaction: transaction, namespace: Namespaces.Message.Local)
        let timestamp = Int32(account.network.context.globalTime())
        let globallyUniqueId = Int64.random(in: Int64.min ... Int64.max)

        // Empty flags: outgoing and delivered-looking, not .Sending (so the
        // pending-message manager never tries to deliver it) and not .Incoming.
        let flags = StoreMessageFlags()

        let storeMessage = StoreMessage(
            id: localId,
            customStableId: nil,
            globallyUniqueId: globallyUniqueId,
            groupingKey: nil,
            threadId: nil,
            timestamp: timestamp,
            flags: flags,
            tags: [],
            globalTags: [],
            localTags: [],
            forwardInfo: nil,
            authorId: accountPeerId,
            text: "",
            attributes: attributes,
            media: media
        )
        let _ = transaction.addMessages([storeMessage], location: .Random)
        return localId
    }
}
