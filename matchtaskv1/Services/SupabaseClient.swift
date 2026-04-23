import Foundation
import os

// MARK: - Supabase Client Singleton
// Initializes and provides the shared Supabase client.
// Replace AppConfig values with real credentials to connect.
//
// NOTE: This file uses a lightweight wrapper until supabase-swift SPM package is added.
// Once added, replace SupabaseManager with the real Supabase.SupabaseClient.

final class SupabaseManager {
    static let shared = SupabaseManager()

    let baseURL: String
    let anonKey: String

    private init() {
        self.baseURL = AppConfig.supabaseURL
        self.anonKey = AppConfig.supabaseAnonKey
        AppLogger.network.debug("SupabaseManager initialized with URL: \(self.baseURL)")
    }

    // MARK: - HTTP Helpers

    /// Builds a URLRequest for a Supabase REST endpoint
    func request(path: String, method: String = "GET", body: Data? = nil, accessToken: String? = nil) -> URLRequest {
        var request = URLRequest(url: URL(string: "\(baseURL)/rest/v1/\(path)")!)
        request.httpMethod = method
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(anonKey, forHTTPHeaderField: "apikey")
        if let token = accessToken {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        } else {
            request.setValue("Bearer \(anonKey)", forHTTPHeaderField: "Authorization")
        }
        request.httpBody = body
        return request
    }

    /// Builds a URLRequest for a Supabase Auth endpoint
    func authRequest(path: String, method: String = "POST", body: Data? = nil) -> URLRequest {
        var request = URLRequest(url: URL(string: "\(baseURL)/auth/v1/\(path)")!)
        request.httpMethod = method
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(anonKey, forHTTPHeaderField: "apikey")
        request.httpBody = body
        return request
    }

    /// Builds a URLRequest for a Supabase RPC function
    func rpcRequest(function: String, body: Data? = nil, accessToken: String? = nil) -> URLRequest {
        var request = URLRequest(url: URL(string: "\(baseURL)/rest/v1/rpc/\(function)")!)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(anonKey, forHTTPHeaderField: "apikey")
        if let token = accessToken {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        request.httpBody = body
        return request
    }

    /// Builds a URLRequest for Supabase Storage
    func storageRequest(bucket: String, path: String, method: String = "POST", accessToken: String? = nil) -> URLRequest {
        var request = URLRequest(url: URL(string: "\(baseURL)/storage/v1/object/\(bucket)/\(path)")!)
        request.httpMethod = method
        request.setValue(anonKey, forHTTPHeaderField: "apikey")
        if let token = accessToken {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        return request
    }
}
