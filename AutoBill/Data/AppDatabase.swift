import AutoBillCore
import Foundation
import SwiftData

enum AppDatabase {
    /// 整个进程共用一个容器。打开失败时保留错误交给界面显示，绝不自动删库重建。
    static let shared: Result<ModelContainer, Error> = Result {
        #if DEBUG
        if SampleData.isRequested { return try SampleData.makeContainer() }
        #endif
        return try open(inMemory: false)
    }

    static func open(inMemory: Bool) throws -> ModelContainer {
        let configuration = ModelConfiguration(isStoredInMemoryOnly: inMemory)
        let container = try ModelContainer(
            for: BillTransaction.self, BillCategory.self,
            configurations: configuration
        )
        try seedDefaultCategories(in: ModelContext(container))
        return container
    }

    /// 补上缺少的内置分类，不改动已有分类。
    private static func seedDefaultCategories(in context: ModelContext) throws {
        let existingIDs = Set(try context.fetch(FetchDescriptor<BillCategory>()).map(\.id))
        let missing = DefaultCategories.all.filter { !existingIDs.contains($0.id) }
        guard !missing.isEmpty else { return }
        for record in missing {
            context.insert(BillCategory(record: record))
        }
        try context.save()
    }
}

extension ModelContext {
    /// 保存失败时撤销未保存的修改，避免界面显示与磁盘不一致。
    func saveOrRollback() throws {
        do {
            try save()
        } catch {
            rollback()
            throw error
        }
    }
}
