
import SwiftUI

enum RemoteCommand: Int {
    case power = 116
    case one = 2, two = 3, three = 4
    case four = 5, five = 6, six = 7
    case seven = 8, eight = 9, nine = 10, zero = 11
    
    case ok = 352, up = 103, down = 108, left  = 105, right = 106
    case exit = 174, menu = 139
    
    case volUp = 115, volDown = 114, mute = 113
    case chUp = 492, chDown = 403
    
    case red = 398, green = 399, yellow = 400, blue = 401
    
    case play = 207, pause = 119, stop = 128, rec = 167
    case rew = 168, ff = 208
    
}

class VuManager: ObservableObject {
    @AppStorage("receiver_ip") var ipAddress: String = "192.168.88.199"

    func send(_ command: RemoteCommand){
        guard let url = URL(string: "http://\(ipAddress)/web/remotecontrol?command=\(command.rawValue)") else { return }
        
        let haptic = UIImpactFeedbackGenerator(style: .medium)
        haptic.impactOccurred()
        Task{
            do {
                let _ = try await URLSession.shared.data(from: url)
                print("Code Send : \(command)")
            } catch {
                print("Error : \(error.localizedDescription)")
            }
        }
    }
}

struct MyButton: View {
    let title: String
    let icon: String?
    let color: Color
    var w: CGFloat = 75
    var h: CGFloat = 75
    let action: () -> Void
    var body: some View{
        Button(action: action){
            ZStack{
                RoundedRectangle(cornerRadius: 18)
                    .fill(color.opacity(0.15))
                    .shadow(radius: 1)
                
                if let iconName = icon {
                    Image(systemName: iconName)
                        .font(.title2)
                        .foregroundColor(color)
                } else {
                    Text(title)
                        .font(.headline)
                        .foregroundColor(color)
                }
            }
            
        }
        .frame(width: w, height: h)
    }
}

struct TabNumbers: View {
    @ObservedObject var api: VuManager
    let cols = [GridItem(.flexible()),GridItem(.flexible()),GridItem(.flexible())]
    var body: some View {
        VStack(spacing:25){
            LazyVGrid(columns: cols,spacing: 20){
                ForEach(1...9,id: \.self) { num in
                    MyButton(title: "\(num)", icon: nil, color: .primary){
                        api.send(RemoteCommand(rawValue: num + 1)!)
                    }
                }
                MyButton(title: "VOL-", icon: "speaker.minus", color: .gray){api.send(.volDown)}
                MyButton(title: "0", icon: nil, color: .primary){api.send(.zero)}
                MyButton(title: "VOL+", icon: "speaker.plus", color: .gray){api.send(.volUp)}
            }
            .padding()
            
            HStack(spacing: 40){
                MyButton(title: "MUTE", icon: "speaker.slash.fill", color: .orange){api.send(.mute)}
                MyButton(title: "POWER", icon: "power", color: .red){api.send(.power)}
            }
        }
    }
}
struct TabControl : View {
    @ObservedObject var api: VuManager
    var body: some View {
        VStack(spacing: 30){
            HStack(spacing:15){
                MyButton(title: "", icon: "circle.fill", color: .red, w: 60, h: 40){api.send(.red)}
                MyButton(title: "", icon: "circle.fill", color: .green, w: 60 , h: 40){api.send(.green)}
                MyButton(title: "", icon: "circle.fill", color: .yellow, w: 60 , h: 40){api.send(.yellow)}
                MyButton(title: "", icon: "circle.fill", color: .blue, w: 60, h: 40){api.send(.blue)}
            }
            Divider()
            ZStack{
                Circle().fill(Color.gray.opacity(0.1)).frame(width: 260, height: 260)
                VStack{
                    MyButton(title: "UP", icon: "chevron.up", color: .primary){api.send(.up)}
                    HStack(spacing: 20){
                        MyButton(title: "LEFT", icon: "chevron.left", color: .primary){api.send(.left)}
                        Button(action: {api.send(.ok)}) {
                            Circle().fill(Color.blue).frame(width: 70, height: 70)
                                .overlay(Text("OK").bold().foregroundColor(.white)).shadow(radius: 4)
                        }
                        MyButton(title: "RIGHT", icon: "chevron.right", color: .primary){api.send(.right)}
                    }
                    MyButton(title: "DOWN", icon: "chevron.down", color: .primary){api.send(.down)}
                }
            }
            HStack(spacing: 60) {
                MyButton(title: "MENU", icon: "list.bullet", color: .purple){api.send(.menu)}
                MyButton(title: "EXIT", icon: "arrow.uturn.left", color: .red){api.send(.exit)}
            }
        }
    }
}

struct TabMedia: View {
    @ObservedObject var api: VuManager
    var body: some View {
        VStack(spacing: 40) {
            Text("Video Control").font(.caption).foregroundColor(.gray)
            HStack(spacing: 30) {
                MyButton(title: "PLAY", icon: "play.fill", color: .green, w: 90){api.send(.play)}
                MyButton(title: "PUSE", icon: "pause.fill", color: .orange, w: 90){api.send(.pause)}
            }
            HStack(spacing: 20){
                MyButton(title: "REW", icon: "backward.fill", color: .primary){api.send(.rew)}
                MyButton(title: "STOP", icon: "stop.fill", color: .red){api.send(.stop)}
                MyButton(title: "FF", icon: "forward.fill", color: .primary){api.send(.ff)}
            }
            Divider()
            MyButton(title: "RECORD", icon: "record.circle", color: .red, w: 200){api.send(.rec)}
        }
    }
}
struct ContentView: View {
    @StateObject var manager = VuManager()
    @State private var showSettings = false
    
    var body: some View {
        NavigationView{
            TabView{
                TabNumbers(api: manager).tabItem{Label("Numbers",systemImage: "squareshape.split.3x3")}
                TabControl(api: manager).tabItem{Label("Control", systemImage: "dpad.fill")}
                TabMedia(api: manager).tabItem{Label("Media", systemImage: "play.rectangle")}
            }
            .navigationTitle("Vu+ Remote")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button(action: {showSettings.toggle()}) {Image(systemName: "gearshape.fill")}
                }
            }
            .sheet(isPresented: $showSettings){
                Form {
                    Section(header: Text("Connection")){
                        Text("IP Address").font(.caption).foregroundColor(.gray)
                        TextField("192.168.1.50",text: $manager.ipAddress).keyboardType(.decimalPad)
                    }
                    Section{ Button("Close"){showSettings = false}}
                }
            }
        }
    }
}


