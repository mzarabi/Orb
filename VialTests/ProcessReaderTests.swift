import Testing
@testable import Vial

struct ProcessReaderTests {
    let sample = """
        618  26.6 336528 /System/Library/PrivateFrameworks/SkyLight.framework/Resources/WindowServer
      87314  24.4 325104 /Applications/T3 Code (Beta).app/Contents/Frameworks/T3 Code (Beta) Helper (Renderer).app/Contents/MacOS/T3 Code (Beta) Helper (Renderer)
      87307  14.7  91008 /Applications/T3 Code (Beta).app/Contents/Frameworks/T3 Code (Beta) Helper.app/Contents/MacOS/T3 Code (Beta) Helper
          0   3.0   1000 kernel_task
      garbage line
    """

    @Test func parsesPathsWithSpaces() {
        let lines = ProcessReader.parse(sample)
        #expect(lines.count == 4)
        let helper = "/Applications/T3 Code (Beta).app/Contents/Frameworks/T3 Code (Beta) Helper (Renderer).app"
            + "/Contents/MacOS/T3 Code (Beta) Helper (Renderer)"
        #expect(lines[1] == ProcessReader.Line(pid: 87314, cpu: 24.4, rss: 325_104, path: helper))
    }

    @Test func groupsHelpersIntoTheirApp() throws {
        let entries = ProcessReader.group(ProcessReader.parse(sample), cores: 10)
        #expect(entries.count == 3)
        let app = try #require(entries.first { $0.name == "T3 Code (Beta)" })
        #expect(app.isApp)
        #expect(app.id == "/Applications/T3 Code (Beta).app")
        #expect(abs(app.cpu - 0.0391) < 0.0001)
        #expect(app.memory == (325_104 + 91_008) * 1024)
        let server = try #require(entries.first { $0.name == "WindowServer" })
        #expect(!server.isApp)
    }

    @Test func identityOfAnAppAndAPlainProcess() {
        #expect(ProcessReader.identity(of: "/Applications/Safari.app/Contents/MacOS/Safari") == ("/Applications/Safari.app", "Safari", true))
        #expect(ProcessReader.identity(of: "/usr/sbin/mDNSResponder") == ("/usr/sbin/mDNSResponder", "mDNSResponder", false))
        #expect(ProcessReader.identity(of: "kernel_task") == ("kernel_task", "kernel_task", false))
    }

    @Test func topSortsByTheRequestedMetric() {
        let entries = [
            ProcessEntry(id: "a", name: "a", isApp: false, cpu: 0.5, memory: 1),
            ProcessEntry(id: "b", name: "b", isApp: false, cpu: 0.1, memory: 9),
            ProcessEntry(id: "c", name: "c", isApp: false, cpu: 0.3, memory: 5),
        ]
        #expect(ProcessReader.top(entries, by: .cpu, count: 2).map(\.id) == ["a", "c"])
        #expect(ProcessReader.top(entries, by: .memory, count: 2).map(\.id) == ["b", "c"])
    }

    @Test func liveListIncludesSystemProcesses() async throws {
        let list = await ProcessReader.read()
        let entries = try #require(list)
        #expect(entries.contains { $0.name == "WindowServer" }, "ps sees root and system-user processes")
        #expect(entries.contains { $0.name == "launchd" }, "and root's")
    }
}
