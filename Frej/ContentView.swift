import SwiftUI



struct ContentView: View {
    var body: some View {
        FrejView().background(Rectangle().fill(Color.black))
    }
}

#if !os(Android)
struct ContentView_Previews: PreviewProvider {
    static var previews: some View {
        ContentView()
    }
}
#endif
