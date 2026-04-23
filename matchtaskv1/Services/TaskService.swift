import Foundation
import os

// MARK: - TaskService
// Handles task CRUD, state transitions, feed queries, and slot management.
// State transitions are validated client-side and enforced server-side via RPC.

final class TaskService {
    static let shared = TaskService()
    private let supabase = SupabaseManager.shared
    private let decoder: JSONDecoder = {
        let d = JSONDecoder()
        // PostgreSQL/Supabase returns ISO8601; Postgres uses T separator + fractional seconds + timezone (e.g. +08:00 or Z)
        d.dateDecodingStrategy = .custom { decoder in
            let container = try decoder.singleValueContainer()
            let str = try container.decode(String.self)
            let formatter = ISO8601DateFormatter()
            // Try: with fractional seconds + timezone (Postgres default: "2022-03-31T17:39:23.123+00" or "..Z")
            formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds, .withTimeZone]
            if let date = formatter.date(from: str) { return date }
            // Try: fractional seconds only, no timezone
            formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
            if let date = formatter.date(from: str) { return date }
            // Try: no fractional seconds
            formatter.formatOptions = [.withInternetDateTime]
            if let date = formatter.date(from: str) { return date }
            // Try: RFC3339 with space (some APIs use "2022-03-31 17:39:23+00")
            let rfc3339 = DateFormatter()
            rfc3339.dateFormat = "yyyy-MM-dd'T'HH:mm:ss.SSSSSSXXXXX"
            rfc3339.locale = Locale(identifier: "en_US_POSIX")
            rfc3339.timeZone = TimeZone(secondsFromGMT: 0)
            if let date = rfc3339.date(from: str) { return date }
            rfc3339.dateFormat = "yyyy-MM-dd'T'HH:mm:ssXXXXX"
            if let date = rfc3339.date(from: str) { return date }
            rfc3339.dateFormat = "yyyy-MM-dd HH:mm:ss.SSSSSSXXXXX"
            if let date = rfc3339.date(from: str) { return date }
            rfc3339.dateFormat = "yyyy-MM-dd HH:mm:ssXXXXX"
            if let date = rfc3339.date(from: str) { return date }
            AppLogger.tasks.error("Date decode failed for: \(str)")
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Invalid date: \(str)")
        }
        return d
    }()
    private let encoder: JSONEncoder = {
        let e = JSONEncoder()
        e.dateEncodingStrategy = .iso8601
        return e
    }()

    private init() {}

    // MARK: - Fetch Feed

    /// Loads available tasks for the feed (posted, with remaining slots)
    func fetchFeed(
        accessToken: String,
        category: TaskCategory? = nil,
        minPayout: Double? = nil,
        locationType: TaskLocationType? = nil,
        sortBy: FeedSortOption = .newest
    ) async throws -> [TaskItem] {
        AppLogger.tasks.debug("Fetching feed — sort: \(sortBy.rawValue)")

        var path = "tasks?state=eq.posted&select=*"

        if let category {
            path += "&category=eq.\(category.rawValue)"
        }
        if let minPayout {
            path += "&provider_payout=gte.\(minPayout)"
        }
        if let locationType {
            path += "&location_type=eq.\(locationType.rawValue)"
        }

        // Sort order
        switch sortBy {
        case .newest:
            path += "&order=created_at.desc"
        case .highestPayout:
            path += "&order=provider_payout.desc"
        case .expiringSoon:
            path += "&order=complete_by_deadline.asc"
        case .closest:
            // Distance sorting handled client-side after fetch
            path += "&order=created_at.desc"
        }

        let request = supabase.request(path: path, accessToken: accessToken)
        let (data, _) = try await URLSession.shared.data(for: request)
        let tasks = try decoder.decode([TaskItem].self, from: data)

        AppLogger.tasks.debug("Feed loaded: \(tasks.count) tasks")
        return tasks
    }

    // MARK: - Fetch Single Task

    func fetchTask(id: UUID, accessToken: String) async throws -> TaskItem {
        AppLogger.tasks.debug("Fetching task: \(id)")
        // Join profiles to get creator display_name for "Message [name]" and metadata
        let select = "*,profiles!creator_id(display_name)"
        var cs = CharacterSet.urlQueryAllowed
        cs.remove(charactersIn: "&+")
        let path = "tasks?id=eq.\(id.uuidString)&select=\(select.addingPercentEncoding(withAllowedCharacters: cs) ?? select)"
        let request = supabase.request(path: path, accessToken: accessToken)
        let (data, _) = try await URLSession.shared.data(for: request)
        if let rows = try? decoder.decode([TaskItemRow].self, from: data), let row = rows.first {
            return row.toTaskItem()
        }
        // Fallback: plain fetch (creator name will be nil)
        let requestPlain = supabase.request(path: "tasks?id=eq.\(id.uuidString)&select=*", accessToken: accessToken)
        let (dataPlain, _) = try await URLSession.shared.data(for: requestPlain)
        let tasks = try decoder.decode([TaskItem].self, from: dataPlain)
        guard let task = tasks.first else { throw TaskError.notFound }
        return task
    }

    // MARK: - Create Task
    // Uses create_task RPC so creator_id (creator) is set from auth.uid() server-side (bypasses RLS issues)

    func createTask(_ task: CreateTaskRequest, accessToken: String) async throws -> TaskItem {
        AppLogger.tasks.debug("Creating task: \(task.title)")

        // Use ISO8601 with fractional seconds for Postgres timestamptz compatibility
        let dateFormatter = ISO8601DateFormatter()
        dateFormatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        dateFormatter.timeZone = TimeZone(identifier: "UTC")
        let deadlineStr = dateFormatter.string(from: task.completeByDeadline)

        var params: [String: Any] = [
            "p_title": task.title,
            "p_category": task.category.rawValue,
            "p_provider_payout": task.providerPayout,
            "p_location_type": task.locationType.rawValue,
            "p_complete_by_deadline": deadlineStr,
            "p_proof_requirement": task.proofRequirement.rawValue,
            "p_total_slots": task.totalSlots,
            "p_offers_enabled": task.offersEnabled
        ]
        if let desc = task.description { params["p_description"] = desc }
        if let lat = task.latitude { params["p_latitude"] = lat }
        if let lng = task.longitude { params["p_longitude"] = lng }
        if let radius = task.radiusMeters { params["p_radius_meters"] = radius }

        let body = try JSONSerialization.data(withJSONObject: params)
        let request = supabase.rpcRequest(function: "create_task", body: body, accessToken: accessToken)
        let (data, response) = try await URLSession.shared.data(for: request)

        guard let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode == 200 else {
            let errorBody = String(data: data, encoding: .utf8) ?? "Unknown"
            let code = (response as? HTTPURLResponse)?.statusCode ?? 0
            AppLogger.tasks.error("Create task failed: \(errorBody)")
            print("[MatchTask] Create task HTTP error (\(code)): \(errorBody)")
            throw TaskError.createFailedWithDetail("HTTP \(code): \(errorBody)")
        }

        // PostgREST can return: single object, array, or wrapped in function name
        let created: TaskItem
        do {
            if let single = try? decoder.decode(TaskItem.self, from: data) {
                created = single
            } else if let array = try? decoder.decode([TaskItem].self, from: data), let first = array.first {
                created = first
            } else if let wrapped = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                      let taskData = wrapped["create_task"] ?? wrapped.values.first,
                      let taskJson = try? JSONSerialization.data(withJSONObject: taskData),
                      let task = try? decoder.decode(TaskItem.self, from: taskJson) {
                created = task
            } else {
                // Last attempt: decode directly (throws DecodingError which we catch below for logging)
                created = try decoder.decode(TaskItem.self, from: data)
            }
        } catch let error as DecodingError {
            let raw = String(data: data, encoding: .utf8) ?? "nil"
            let context: String
            switch error {
            case .keyNotFound(let key, let ctx):
                context = "Missing key: \(key.stringValue) — \(ctx.debugDescription)"
            case .typeMismatch(let type, let ctx):
                context = "Type mismatch for \(type) at \(ctx.codingPath.map { $0.stringValue }.joined(separator: ".")) — \(ctx.debugDescription)"
            case .valueNotFound(let type, let ctx):
                context = "Value not found for \(type) — \(ctx.debugDescription)"
            case .dataCorrupted(let ctx):
                context = "Data corrupted: \(ctx.debugDescription)"
            @unknown default:
                context = error.localizedDescription
            }
            AppLogger.tasks.error("Create task decode failed — \(context). Raw: \(raw.prefix(500))...")
            print("[MatchTask] Create task decode failed — \(context)")
            print("[MatchTask] Raw response: \(raw.prefix(800))")
            throw TaskError.createFailedWithDetail(context)
        } catch {
            AppLogger.tasks.error("Create task decode failed — \(error.localizedDescription)")
            print("[MatchTask] Create task failed: \(error.localizedDescription)")
            throw TaskError.createFailedWithDetail(error.localizedDescription)
        }
        AppLogger.tasks.debug("Task created: \(created.id)")
        return created
    }

    // MARK: - Accept Offer (creator accepts provider's offer)
    /// Creator accepts a provider's offer. Updates offer, task state, creates slot. Use this instead of acceptTask when accepting an offer.
    func acceptOffer(offerId: UUID, accessToken: String) async throws -> TaskSlot {
        AppLogger.tasks.debug("Accepting offer \(offerId)")
        let body = try encoder.encode(["p_offer_id": offerId.uuidString])
        let request = supabase.rpcRequest(function: "accept_offer", body: body, accessToken: accessToken)
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            let errorBody = String(data: data, encoding: .utf8) ?? "Unknown"
            AppLogger.tasks.error("Accept offer failed: \(errorBody)")
            throw TaskError.acceptFailed(errorBody)
        }
        return try decoder.decode(TaskSlot.self, from: data)
    }

    // MARK: - Accept Task (single slot)
    /// Provider accepts at listed price (instant accept). For offer acceptance, use acceptOffer instead.
    func acceptTask(taskId: UUID, providerId: UUID, accessToken: String) async throws -> TaskSlot {
        AppLogger.tasks.debug("Accepting task: \(taskId) by provider: \(providerId)")

        let body = try encoder.encode([
            "p_task_id": taskId.uuidString,
            "p_provider_id": providerId.uuidString
        ])
        let request = supabase.rpcRequest(function: "accept_task", body: body, accessToken: accessToken)
        let (data, response) = try await URLSession.shared.data(for: request)

        guard let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode == 200 else {
            let errorBody = String(data: data, encoding: .utf8) ?? "Unknown"
            AppLogger.tasks.error("Accept task failed: \(errorBody)")
            throw TaskError.acceptFailed(errorBody)
        }

        return try decoder.decode(TaskSlot.self, from: data)
    }

    // MARK: - Cancel Task

    func cancelTask(taskId: UUID, reason: String, accessToken: String) async throws {
        AppLogger.tasks.debug("Cancelling task: \(taskId) — reason: \(reason)")

        let body = try encoder.encode([
            "p_task_id": taskId.uuidString,
            "p_reason": reason
        ])
        let request = supabase.rpcRequest(function: "cancel_task", body: body, accessToken: accessToken)
        let (data, response) = try await URLSession.shared.data(for: request)

        guard let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode == 200 else {
            let errorBody = String(data: data, encoding: .utf8) ?? "Unknown"
            AppLogger.tasks.error("Cancel task failed: \(errorBody)")
            throw TaskError.cancelFailed
        }

        AppLogger.tasks.debug("Task cancelled successfully")
    }

    // MARK: - Fetch My Tasks

    /// Fetches tasks where user is creator or provider
    func fetchMyTasks(userId: UUID, role: TaskRole, accessToken: String) async throws -> [TaskItem] {
        AppLogger.tasks.debug("Fetching \(role.rawValue) tasks for user: \(userId)")

        let path: String
        switch role {
        case .creator:
            path = "tasks?creator_id=eq.\(userId.uuidString)&select=*&order=created_at.desc"
        case .provider:
            // Provider tasks are fetched via task_slots join (DB column: provider_id)
            path = "tasks?select=*,task_slots!inner(provider_id)&task_slots.provider_id=eq.\(userId.uuidString)&order=created_at.desc"
        case .viewer:
            // Viewer has no assigned tasks; return empty
            return []
        }

        let request = supabase.request(path: path, accessToken: accessToken)
        let (data, _) = try await URLSession.shared.data(for: request)
        return try decoder.decode([TaskItem].self, from: data)
    }

    // MARK: - Fetch User Pending Offers

    /// Fetches pending offers made by the user (provider). Used to show "Offered" state and include in Activity/Your Tasks.
    func fetchUserPendingOffers(providerId: UUID, accessToken: String) async throws -> [Offer] {
        AppLogger.tasks.debug("Fetching pending offers for provider \(providerId)")
        let request = supabase.request(
            path: "offers?provider_id=eq.\(providerId.uuidString)&status=eq.pending&select=*&order=created_at.desc",
            accessToken: accessToken
        )
        let (data, _) = try await URLSession.shared.data(for: request)
        return try decoder.decode([Offer].self, from: data)
    }

    // MARK: - Create Offer

    /// Submits a custom payout offer from provider to creator. No chat negotiation — offer is the mechanism.
    func createOffer(taskId: UUID, providerId: UUID, amount: Double, message: String?, accessToken: String) async throws {
        AppLogger.tasks.debug("Creating offer of \(amount) for task \(taskId)")
        let offer = Offer(
            id: UUID(),
            taskId: taskId,
            providerId: providerId,
            amount: amount,
            message: message,
            status: .pending,
            createdAt: Date.now,
            updatedAt: Date.now,
            providerDisplayName: nil,
            providerReputation: nil,
            providerCompletionRate: nil
        )
        let body = try encoder.encode(offer)
        let request = supabase.request(path: "offers", method: "POST", body: body, accessToken: accessToken)
        let (_, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            throw TaskError.createFailed
        }
        AppLogger.tasks.debug("Offer created successfully")
    }

    // MARK: - Fetch Task Slots

    func fetchSlots(taskId: UUID, accessToken: String) async throws -> [TaskSlot] {
        AppLogger.tasks.debug("Fetching slots for task: \(taskId)")
        // Join profiles to get provider display_name for "Waiting for [name]" and "Message [name]"
        let select = "*,profiles!provider_id(display_name)"
        var cs = CharacterSet.urlQueryAllowed
        cs.remove(charactersIn: "&+") // Keep !() for PostgREST
        let path = "task_slots?task_id=eq.\(taskId.uuidString)&select=\(select.addingPercentEncoding(withAllowedCharacters: cs) ?? select)"
        let request = supabase.request(path: path, accessToken: accessToken)
        let (data, _) = try await URLSession.shared.data(for: request)
        if let rows = try? decoder.decode([TaskSlotRow].self, from: data) {
            return rows.map { $0.toTaskSlot() }
        }
        // Fallback: plain fetch (provider names will be nil)
        let requestPlain = supabase.request(path: "task_slots?task_id=eq.\(taskId.uuidString)&select=*", accessToken: accessToken)
        let (dataPlain, _) = try await URLSession.shared.data(for: requestPlain)
        return try decoder.decode([TaskSlot].self, from: dataPlain)
    }
}

// MARK: - TaskSlotRow (API response with joined profiles)
// PostgREST returns profiles: { display_name } from join.

private struct TaskSlotRow: Codable {
    let id: UUID
    let taskId: UUID
    let providerId: UUID
    var state: TaskState
    var acceptedAt: Date
    var proofSubmittedAt: Date?
    var disputeWindowEndsAt: Date?
    var completedAt: Date?
    var cancelledAt: Date?
    var cancellationReason: String?
    var profiles: ProfileDisplay?

    enum CodingKeys: String, CodingKey {
        case id
        case taskId = "task_id"
        case providerId = "provider_id"
        case state
        case acceptedAt = "accepted_at"
        case proofSubmittedAt = "proof_submitted_at"
        case disputeWindowEndsAt = "dispute_window_ends_at"
        case completedAt = "completed_at"
        case cancelledAt = "cancelled_at"
        case cancellationReason = "cancellation_reason"
        case profiles
    }

    struct ProfileDisplay: Codable {
        let displayName: String?
        enum CodingKeys: String, CodingKey { case displayName = "display_name" }
    }

    func toTaskSlot() -> TaskSlot {
        TaskSlot(
            id: id,
            taskId: taskId,
            providerId: providerId,
            state: state,
            acceptedAt: acceptedAt,
            proofSubmittedAt: proofSubmittedAt,
            disputeWindowEndsAt: disputeWindowEndsAt,
            completedAt: completedAt,
            cancelledAt: cancelledAt,
            cancellationReason: cancellationReason,
            providerDisplayName: profiles?.displayName,
            providerReputation: nil
        )
    }
}

// MARK: - TaskItemRow (API response with joined creator profile)
// PostgREST returns profiles: { display_name } from creator_id join.

private struct TaskItemRow: Codable {
    let id: UUID
    let creatorId: UUID
    var title: String
    var description: String?
    var category: TaskCategory
    var providerPayout: Double
    var listedPayout: Double?
    var state: TaskState
    var locationType: TaskLocationType
    var latitude: Double?
    var longitude: Double?
    var radiusMeters: Double?
    var completeByDeadline: Date
    var proofRequirement: ProofRequirement
    var totalSlots: Int
    var filledSlots: Int
    var offersEnabled: Bool
    var createdAt: Date
    var updatedAt: Date
    var profiles: CreatorProfileDisplay?

    enum CodingKeys: String, CodingKey {
        case id
        case creatorId = "creator_id"
        case title
        case description
        case category
        case providerPayout = "provider_payout"
        case listedPayout = "listed_payout"
        case state
        case locationType = "location_type"
        case latitude
        case longitude
        case radiusMeters = "radius_meters"
        case completeByDeadline = "complete_by_deadline"
        case proofRequirement = "proof_requirement"
        case totalSlots = "total_slots"
        case filledSlots = "filled_slots"
        case offersEnabled = "offers_enabled"
        case createdAt = "created_at"
        case updatedAt = "updated_at"
        case profiles
    }

    struct CreatorProfileDisplay: Codable {
        let displayName: String?
        enum CodingKeys: String, CodingKey { case displayName = "display_name" }
    }

    func toTaskItem() -> TaskItem {
        TaskItem(
            id: id,
            creatorId: creatorId,
            title: title,
            description: description,
            category: category,
            providerPayout: providerPayout,
            listedPayout: listedPayout,
            state: state,
            locationType: locationType,
            latitude: latitude,
            longitude: longitude,
            radiusMeters: radiusMeters,
            completeByDeadline: completeByDeadline,
            proofRequirement: proofRequirement,
            totalSlots: totalSlots,
            filledSlots: filledSlots,
            offersEnabled: offersEnabled,
            createdAt: createdAt,
            updatedAt: updatedAt,
            creatorDisplayName: profiles?.displayName,
            creatorReputation: nil,
            distanceMeters: nil
        )
    }
}

// MARK: - Supporting Types

struct CreateTaskRequest: Codable {
    let creatorId: UUID
    let title: String
    let description: String?
    let category: TaskCategory
    let providerPayout: Double
    let locationType: TaskLocationType
    let latitude: Double?
    let longitude: Double?
    let radiusMeters: Double?
    let completeByDeadline: Date
    let proofRequirement: ProofRequirement
    let totalSlots: Int
    let offersEnabled: Bool

    enum CodingKeys: String, CodingKey {
        case creatorId = "creator_id"
        case title, description, category
        case providerPayout = "provider_payout"
        case locationType = "location_type"
        case latitude, longitude
        case radiusMeters = "radius_meters"
        case completeByDeadline = "complete_by_deadline"
        case proofRequirement = "proof_requirement"
        case totalSlots = "total_slots"
        case offersEnabled = "offers_enabled"
    }
}

enum FeedSortOption: String, CaseIterable {
    case newest = "newest"
    case highestPayout = "highest_payout"
    case expiringSoon = "expiring_soon"
    case closest = "closest"

    var displayLabel: String {
        switch self {
        case .newest: return "Newest"
        case .highestPayout: return "Highest Payout"
        case .expiringSoon: return "Expiring Soon"
        case .closest: return "Closest"
        }
    }
}

enum TaskRole: String {
    case creator
    case provider
    case viewer  // Neither creator nor provider (e.g. browsing feed)
}

enum TaskError: LocalizedError {
    case notFound
    case createFailed
    case createFailedWithDetail(String)
    case acceptFailed(String)
    case cancelFailed
    case alreadyAccepted
    case slotsFull

    var errorDescription: String? {
        switch self {
        case .notFound: return "Task not found."
        case .createFailed: return "Failed to create task."
        case .createFailedWithDetail(let detail): return "Failed to create task: \(detail)"
        case .acceptFailed(let msg): return "Failed to accept task: \(msg)"
        case .cancelFailed: return "Failed to cancel task."
        case .alreadyAccepted: return "You have already accepted this task."
        case .slotsFull: return "All slots for this task are filled."
        }
    }
}
