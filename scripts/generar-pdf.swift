import AppKit
import CoreImage
import CoreImage.CIFilterBuiltins
import PDFKit
import WebKit

func fail(_ message: String) -> Never {
    fputs("\(message)\n", stderr)
    exit(1)
}

func writeA4PDF(_ data: Data, to outputURL: URL) throws {
    let pageSize = CGSize(width: 595.28, height: 841.89)
    guard let sourceDocument = PDFDocument(data: data),
          let sourcePage = sourceDocument.page(at: 0),
          let pageReference = sourcePage.pageRef else {
        throw NSError(domain: "GiftPDF", code: 1, userInfo: [NSLocalizedDescriptionKey: "No se pudo leer la página generada."])
    }

    let sourceBounds = sourcePage.bounds(for: .mediaBox)
    let scale = min(pageSize.width / sourceBounds.width, pageSize.height / sourceBounds.height)
    let offset = CGPoint(
        x: (pageSize.width - sourceBounds.width * scale) / 2,
        y: (pageSize.height - sourceBounds.height * scale) / 2
    )
    var mediaBox = CGRect(origin: .zero, size: pageSize)
    guard let context = CGContext(outputURL as CFURL, mediaBox: &mediaBox, nil) else {
        throw NSError(domain: "GiftPDF", code: 2, userInfo: [NSLocalizedDescriptionKey: "No se pudo crear el archivo PDF."])
    }

    context.beginPDFPage(nil)
    context.setFillColor(red: 0.973, green: 0.953, blue: 0.914, alpha: 1)
    context.fill(mediaBox)
    context.saveGState()
    context.translateBy(x: offset.x, y: offset.y)
    context.scaleBy(x: scale, y: scale)
    context.drawPDFPage(pageReference)
    context.restoreGState()
    context.endPDFPage()
    context.closePDF()
}

let isSurpriseVersion = CommandLine.arguments.count == 3 && CommandLine.arguments[2] == "--sorpresa"

guard (CommandLine.arguments.count == 2 || isSurpriseVersion),
      let siteURL = URL(string: CommandLine.arguments[1]),
      ["http", "https"].contains(siteURL.scheme?.lowercased() ?? ""),
      siteURL.host != nil else {
    fail("Uso: swift scripts/generar-pdf.swift https://tu-url-publica [--sorpresa]")
}

let project = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
let templateName = isSurpriseVersion ? "print-sorpresa.html" : "print.html"
let outputName = isSurpriseVersion ? "valentina-sorpresa-a4.pdf" : "regalo-valentina-a4.pdf"
let htmlURL = project.appendingPathComponent(templateName)
let qrURL = project.appendingPathComponent("assets/images/gift-qr.png")
let pdfURL = project.appendingPathComponent(outputName)

guard FileManager.default.fileExists(atPath: htmlURL.path) else {
    fail("No se encuentra print.html. Ejecuta el comando desde la carpeta del proyecto.")
}

let qrFilter = CIFilter.qrCodeGenerator()
qrFilter.message = Data(siteURL.absoluteString.utf8)
qrFilter.correctionLevel = "H"

guard let qrOutput = qrFilter.outputImage?.transformed(by: CGAffineTransform(scaleX: 12, y: 12)),
      let qrCGImage = CIContext().createCGImage(qrOutput, from: qrOutput.extent) else {
    fail("No se pudo generar el código QR.")
}

let qrBitmap = NSBitmapImageRep(cgImage: qrCGImage)
guard let qrData = qrBitmap.representation(using: .png, properties: [:]) else {
    fail("No se pudo codificar el código QR como PNG.")
}
do {
    try qrData.write(to: qrURL, options: .atomic)
} catch {
    fail("No se pudo guardar el código QR: \(error.localizedDescription)")
}

final class PDFExporter: NSObject, WKNavigationDelegate {
    private let webView: WKWebView
    private let outputURL: URL

    init(webView: WKWebView, outputURL: URL) {
        self.webView = webView
        self.outputURL = outputURL
        super.init()
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            webView.evaluateJavaScript("document.querySelector('.sheet')?.classList.contains('ready-to-print')") { result, error in
                guard error == nil, (result as? Bool) == true else {
                    fail("No se cargó el QR en la maqueta de impresión.")
                }

                webView.createPDF(configuration: WKPDFConfiguration()) { result in
                    switch result {
                    case .success(let data):
                        do {
                            try writeA4PDF(data, to: self.outputURL)
                            print("PDF A4 creado: \(self.outputURL.path)")
                            exit(0)
                        } catch {
                            fail("No se pudo guardar el PDF: \(error.localizedDescription)")
                        }
                    case .failure(let error):
                        fail("No se pudo crear el PDF: \(error.localizedDescription)")
                    }
                }
            }
        }
    }
}

let pageSize = CGSize(width: 595.28, height: 841.89)
let webView = WKWebView(frame: CGRect(origin: .zero, size: pageSize))
webView.appearance = NSAppearance(named: .aqua)
webView.underPageBackgroundColor = NSColor(calibratedRed: 0.973, green: 0.953, blue: 0.914, alpha: 1)
let exporter = PDFExporter(webView: webView, outputURL: pdfURL)
webView.navigationDelegate = exporter
webView.loadFileURL(htmlURL, allowingReadAccessTo: project)

let app = NSApplication.shared
app.setActivationPolicy(.prohibited)
RunLoop.main.run()
