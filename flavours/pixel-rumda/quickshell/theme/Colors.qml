pragma Singleton
import Quickshell
import QtQuick

Singleton {
  property color backgroundColor: Config.pick("#f0c997", "#1c1612")  //bar color
  property color indicatorBGColor: Config.pick("#dba380", "#f0bb90")
  property color borderColor: Config.pick("#f2bc88", "#784D37") // "#603E2C" // "#3A2D22"
  property color barBorderColor: Config.pick("#9b7159", "#784D37")
  property color moduleBG: Config.pick("#f0bb90", "#3d2e21")
  property color accentColor: Config.pick("#a1694d", "#c47c4f")
  property color accent2Color: "#c47c4f"
  property color gradientAccent2Color: Config.pick("#a87358", "#d68e60")  //bottom/right of volume bar
  property color errorColor: "#9A4235"
  property color shadowColor: Config.pick("#9b7159", "#784D37")   // you can disable shadow from config
  property color shadowColorBM: Config.pick("#d19f77", "#654331")
  property color shadowColorDS: Config.pick("#d19f77", "#1C1612")
  property color shadowColorCSquare: Config.pick("#a1694d", "#1C1612")

  // dashboard related colors
  property color dashBGColor: Config.pick("#F5DCC6", "#2b221a")
  property color dashModulesColor: Config.pick("#f2cdac", "#3d2e21")  // color of the inner modules / rectangles
  property color dashBorderColor: Config.pick("#f2bc88", "#3A2D22")     // this is used in the borders / border circle around pfp
  property color dashPFPColor: Config.pick("#F5DCC6", "#2b221a")   // circle around pfp
  // ========================================those are specific to the contribution squares in the commit graph
  property color level0Contrib: Config.pick("#db986e", "#5c3d2d")
  property color level1Contrib: Config.pick("#ba7245", "#9e6d54")
  property color level2Contrib: Config.pick("#9e5b2f", "#cf9174")
  property color level3Contrib: Config.pick("#8f4f24", "#db9d7f")
  property color level4Contrib: Config.pick("#7d431f", "#f7b292")
  //========================================
  property color powerButtons: Config.pick("#F5DCC6", "#2b221a")  // bg color of the buttons (used in all buttons for consistency)
  //========================================
  property color dashAccentColor: Config.pick("#f2bc88", "#3A2D00") // ignore this
  property color notifText1: Config.pick("#4E2E1F", "#f2cdac")
  property color notifBorderCritical: Config.pick("#9A4235", "#2b221a")
  property color notifBorderNormal: Config.pick("#9b7159", "#2b221a")
  property color notifTimeBarCritical: "#9A4235"
  property color notifTimeBarNormal: "#c47c4f"

  property color zoomTint: "#000000"
  property bool devMode: false
  property color devCol1: !devMode ? "transparent" : Config.pick("#889b7159" , "#77DEDF00")
  property color devCol2: !devMode ? "transparent" : "#88FF3030"
}
