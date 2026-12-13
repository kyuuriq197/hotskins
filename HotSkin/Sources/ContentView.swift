//
//  ContentView.swift
//  HotSkin
//

import PhotosUI
import SwiftUI
import UIKit

@MainActor
final class SkinModel: ObservableObject {
    @Published var log: [String] = []
    @Published var errorText: String?
    @Published var exporting = false
    @Published var rendering = false
    @Published var exportURLs: [URL] = []
    private var exportDirectory: URL?

    func render(item: PhotosPickerItem?) {
        guard let item else { return }
        errorText = nil
        rendering = true

        Task {
            defer { rendering = false }
            do {
                guard let data = try await item.loadTransferable(type: Data.self),
                      let image = UIImage(data: data) else {
                    throw NSError(domain: "HotSkin", code: 1, userInfo: [
                        NSLocalizedDescriptionKey: "Не удалось прочитать выбранное фото."
                    ])
                }

                let skins = SkinRenderer.skins(from: image)
                guard !skins.isEmpty else {
                    throw NSError(domain: "HotSkin", code: 2, userInfo: [
                        NSLocalizedDescriptionKey: "Не удалось создать файлы скина."
                    ])
                }

                let directory = FileManager.default.temporaryDirectory
                    .appendingPathComponent("HotSkins-\(UUID().uuidString)", isDirectory: true)
                try FileManager.default.createDirectory(at: directory,
                                                        withIntermediateDirectories: true)
                exportDirectory = directory
                let urls = try skins.sorted { $0.key < $1.key }.map { entry -> URL in
                    let url = directory.appendingPathComponent(entry.key)
                    try entry.value.write(to: url, options: .atomic)
                    return url
                }

                exportURLs = urls
                log.append("Создано файлов скина: \(urls.count).")
                exporting = true
            } catch {
                finishExport()
                errorText = error.localizedDescription
                log.append("Ошибка: \(error.localizedDescription)")
            }
        }
    }

    func finishExport() {
        if let exportDirectory {
            do {
                try FileManager.default.removeItem(at: exportDirectory)
            } catch {
                log.append("Не удалось очистить временные файлы: \(error.localizedDescription)")
            }
        }
        exportDirectory = nil
        exportURLs = []
    }
}

struct ContentView: View {
    @StateObject private var model = SkinModel()
    @State private var pickedItem: PhotosPickerItem?

    var body: some View {
        NavigationStack {
            Form {
                Section("Генератор скинов") {
                    PhotosPicker(selection: $pickedItem, matching: .images) {
                        Label(model.rendering ? "Создание файлов…" : "Выбрать фото",
                              systemImage: "photo")
                    }
                    .disabled(model.rendering || model.exporting)

                    Text("Из фото создаются PNG и PDF-файлы скина. Сохраните их в Files, чтобы использовать в приложении, поддерживающем формат Wallet.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                Section("Wallet") {
                    Label("Прямое изменение карт недоступно в обычном iOS sandbox.",
                          systemImage: "lock")
                        .foregroundStyle(.secondary)
                    Text("Стандартная Apple Developer или Enterprise-подпись не предоставляет доступ к файлам Wallet. Исходники Hotd0g и HDWallet сохранены в проекте, но исключены из этой сборки.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                if let error = model.errorText {
                    Section("Ошибка") {
                        Text(error).foregroundStyle(.red)
                    }
                }

                Section("Лог") {
                    if model.log.isEmpty {
                        Text("Пока нет операций.")
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(Array(model.log.enumerated()), id: \.offset) { _, line in
                            Text(line)
                                .font(.system(.caption, design: .monospaced))
                        }
                    }
                }
            }
            .navigationTitle("HotSkins")
            .navigationBarTitleDisplayMode(.inline)
            .onChange(of: pickedItem) { _, item in
                model.render(item: item)
                pickedItem = nil
            }
            .sheet(isPresented: $model.exporting, onDismiss: model.finishExport) {
                SkinExportPicker(urls: model.exportURLs)
                    .ignoresSafeArea()
            }
        }
    }
}
