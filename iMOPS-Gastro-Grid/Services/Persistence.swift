//
//  Persistence.swift
//  test25B
//  Source: test25B (einziges Vorkommen)
//
//  Created by Andreas Pelczer on 12.12.25.
//

import CoreData
import os

private let logger = Logger(subsystem: "com.deadrabbit.imops", category: "Persistence")

struct PersistenceController {
    static let shared = PersistenceController()

    @MainActor
    static let preview: PersistenceController = {
        let result = PersistenceController(inMemory: true)
        let viewContext = result.container.viewContext
        for _ in 0..<10 {
            let newEvent = Event(context: viewContext)
            newEvent.timeStamp = Date()
        }
        do {
            try viewContext.save()
        } catch {
            let nsError = error as NSError
            logger.error("Preview context save failed: \(nsError.localizedDescription)")
        }
        return result
    }()

    let container: NSPersistentContainer

    init(inMemory: Bool = false) {
        container = NSPersistentContainer(name: "iMOPS_Gastro_Grid")

        if inMemory {
            guard let storeDescription = container.persistentStoreDescriptions.first else {
                logger.error("No persistent store descriptions available for in-memory setup")
                return
            }
            storeDescription.url = URL(fileURLWithPath: "/dev/null")
        }

        let description = container.persistentStoreDescriptions.first
        description?.setOption(true as NSNumber, forKey: NSMigratePersistentStoresAutomaticallyOption)
        description?.setOption(true as NSNumber, forKey: NSInferMappingModelAutomaticallyOption)

        container.loadPersistentStores(completionHandler: { (storeDescription, error) in
            if let error = error as NSError? {
                logger.error("Persistent store loading failed: \(error.localizedDescription), \(error.userInfo)")
            }
        })

        container.viewContext.automaticallyMergesChangesFromParent = true
    }
}
