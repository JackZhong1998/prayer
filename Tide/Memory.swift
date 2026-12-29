import UIKit
import ARKit

final class RoomMemory {
    let queue = DispatchQueue(label:"tide.atlas",qos:.userInitiated)
    static let root = URL.applicationSupportDirectory.appendingPathComponent("TideRooms",isDirectory:true)
    static let key = "tide.selected.room"
    var id = UserDefaults.standard.string(forKey:key) ?? UUID().uuidString
    var marker:String { "TideRoom-" + id }
    var folder: URL { Self.root.appendingPathComponent(id,isDirectory:true) }
    var enabled = false, restoring = false, saving = false
    var previous: Place?
    var lastSave = 0.0, lastFlush = 0.0
    var status = "扫描中"
    func select(_ name:String) {
        id = name
        UserDefaults.standard.set(name,forKey:Self.key)
    }
    func prepare(_ config: ARWorldTrackingConfiguration) {
        enabled = true
        restoring = false
        saving = false
        previous = nil
        lastSave = 0
        lastFlush = 0
        status = "待建图"
        do {
            if !FileManager.default.fileExists(atPath:folder.appendingPathComponent("world.bin").path) {
                // Never reuse an unanchored scan from a previous session.
                if FileManager.default.fileExists(atPath:folder.path) { id = UUID().uuidString }
                select(id)
            }
            var root = Self.root
            try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
            var values = URLResourceValues()
            values.isExcludedFromBackup = true
            try root.setResourceValues(values)
            let file = folder.appendingPathComponent("world.bin")
            guard FileManager.default.fileExists(atPath:file.path) else { return }
            let place = try PropertyListDecoder().decode(Place.self,from:Data(contentsOf:file))
            guard let map = try NSKeyedUnarchiver.unarchivedObject(ofClass:ARWorldMap.self,from:place.map) else {
                throw CocoaError(.fileReadCorruptFile)
            }
            map.anchors.removeAll { $0.name?.hasPrefix("TideRoom-") == true }
            map.anchors.append(ARAnchor(name:marker,transform:matrix_identity_float4x4))
            config.initialWorldMap = map
            previous = place
            restoring = true
            status = "定位中"
        } catch {
            enabled = false
            status = "记忆不可用"
        }
    }
    static func write(_ place:Place, to folder:URL) throws {
        let encoder = PropertyListEncoder()
        encoder.outputFormat = .binary
        try encoder.encode(place).write(to:folder.appendingPathComponent("world.bin"),options:[.atomic,.completeFileProtectionUntilFirstUserAuthentication])
    }
}

extension Ocean {
    @objc func places() {
        let m = memory
        let sheet = UIAlertController(title:"空间记忆 · "+m.status,
            message:"自动保存在本机。换到陌生地点时新建空间，回到原处可切换回来。",preferredStyle:.actionSheet)
        sheet.addAction(UIAlertAction(title:"新建空间，重新扫描",style:.default) { _ in
            self.stop()
            m.select(UUID().uuidString)
            self.start()
        })
        let fm = FileManager.default
        let rooms = (try? fm.contentsOfDirectory(at:RoomMemory.root,includingPropertiesForKeys:nil)) ?? []
        let fmt = DateFormatter()
        fmt.dateFormat = "MM-dd HH:mm"
        for room in rooms.sorted(by:{$0.lastPathComponent<$1.lastPathComponent}) {
            let file = room.appendingPathComponent("world.bin")
            guard let date = try? file.resourceValues(forKeys:[.contentModificationDateKey]).contentModificationDate else { continue }
            let id = room.lastPathComponent
            let label = (id == m.id ? "重新定位" : "切换") + " · " + String(id.prefix(4)) + " · " + fmt.string(from:date)
            sheet.addAction(UIAlertAction(title:label,style:.default) { _ in
                self.stop()
                m.select(id)
                self.start()
            })
        }
        sheet.addAction(UIAlertAction(title:"删除当前空间",style:.destructive) { _ in
            let confirm = UIAlertController(title:"删除当前空间的记忆？",message:"本机保存的定位地图、扫描块和鲸鱼位置将一起删除。",preferredStyle:.alert)
            confirm.addAction(UIAlertAction(title:"取消",style:.cancel))
            confirm.addAction(UIAlertAction(title:"删除",style:.destructive) { _ in
                let old = m.folder
                self.stop()
                m.select(UUID().uuidString)
                m.queue.async {
                    do { try FileManager.default.removeItem(at:old) }
                    catch { DispatchQueue.main.async { self.notice("旧空间删除失败") } }
                }
                self.start()
            })
            self.present(confirm,animated:true)
        })
        sheet.addAction(UIAlertAction(title:"取消",style:.cancel))
        present(sheet,animated:true)
    }

    func remember(_ frame:ARFrame) {
        let m = memory
        guard m.enabled, !m.restoring, !m.saving, frame.timestamp-m.lastSave > 10,
              frame.worldMappingStatus == .mapped || frame.worldMappingStatus == .extending else { return }
        m.saving = true
        m.lastSave = frame.timestamp
        let token = scanID, folder = m.folder
        ocean.session.getCurrentWorldMap { [weak self] map,_ in
            DispatchQueue.main.async {
                guard let self, self.scanID == token else { return }
                guard let map else { m.saving = false; m.status = "等待定位"; return }
                let fish = self.swim, atlas = self.water.cells
                m.queue.async {
                    do {
                        var copy = atlas
                        try copy.flush(folder)
                        let data = try NSKeyedArchiver.archivedData(withRootObject:map,requiringSecureCoding:true)
                        let place = Place(location:fish?.position,heading:fish?.heading,date:Date(),map:data)
                        try RoomMemory.write(place,to:folder)
                        DispatchQueue.main.async {
                            guard self.scanID == token else { return }
                            m.previous = place
                            m.saving = false
                            m.status = "已保存"
                            m.select(m.id)
                        }
                    } catch {
                        DispatchQueue.main.async {
                            guard self.scanID == token else { return }
                            m.saving = false; m.status = "保存失败"
                        }
                    }
                }
            }
        }
    }

    func finishRoom() {
        let m = memory
        guard m.enabled else { return }
        m.enabled = false
        guard !m.restoring else { return }
        let folder = m.folder, atlas = water.cells, fish = swim
        let task = UIApplication.shared.beginBackgroundTask(withName:"保存空间")
        m.queue.async {
            defer { DispatchQueue.main.async { if task != .invalid { UIApplication.shared.endBackgroundTask(task) } } }
            do {
                var copy = atlas
                try copy.flush(folder)
                let file = folder.appendingPathComponent("world.bin")
                if let fish, let bytes = try? Data(contentsOf:file) {
                    var place = try PropertyListDecoder().decode(Place.self,from:bytes)
                    place.location = fish.position
                    place.heading = fish.heading
                    try RoomMemory.write(place,to:folder)
                }
            } catch { NSLog("Tide: failed to save room") }
        }
    }
}
