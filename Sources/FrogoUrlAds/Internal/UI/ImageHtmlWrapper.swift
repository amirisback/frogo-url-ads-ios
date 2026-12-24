import Foundation

/// Generates a lightweight, zero-script HTML5 wrapper that renders a direct image URL
/// aspect-fit on a dark `#0B0D12` backdrop inside the hardened WKWebView.
internal enum ImageHtmlWrapper {
    static func buildHtml(
        imageUrl: String,
        clickUrl: String?,
        altText: String? = nil
    ) -> String {
        let safeImageUrl = escapeHtmlAttribute(imageUrl)
        let safeAlt = escapeHtmlAttribute(altText?.nonBlank ?? "Advertisement")
        let imgTag = "<img src=\"\(safeImageUrl)\" alt=\"\(safeAlt)\" />"
        let bodyContent: String
        if let clickUrl = clickUrl?.nonBlank {
            let safeClickUrl = escapeHtmlAttribute(clickUrl)
            bodyContent = "<a href=\"\(safeClickUrl)\" aria-label=\"\(safeAlt)\">\(imgTag)</a>"
        } else {
            bodyContent = imgTag
        }

        return """
        <!DOCTYPE html>
        <html lang="en">
        <head>
          <meta charset="utf-8" />
          <meta name="viewport" content="width=device-width, initial-scale=1.0, maximum-scale=1.0, user-scalable=no" />
          <style>
            html, body {
              margin: 0;
              padding: 0;
              width: 100%;
              height: 100%;
              background-color: #0B0D12;
              overflow: hidden;
            }
            body {
              display: flex;
              align-items: center;
              justify-content: center;
            }
            a {
              display: flex;
              align-items: center;
              justify-content: center;
              width: 100%;
              height: 100%;
              text-decoration: none;
              -webkit-tap-highlight-color: transparent;
            }
            img {
              max-width: 100%;
              max-height: 100%;
              width: auto;
              height: auto;
              object-fit: contain;
              display: block;
              user-select: none;
              -webkit-user-select: none;
            }
          </style>
        </head>
        <body>\(bodyContent)</body>
        </html>
        """
    }

    internal static func escapeHtmlAttribute(_ value: String) -> String {
        var result = ""
        result.reserveCapacity(value.count + 16)
        for ch in value {
            switch ch {
            case "&": result.append("&amp;")
            case "\"": result.append("&quot;")
            case "'": result.append("&#39;")
            case "<": result.append("&lt;")
            case ">": result.append("&gt;")
            default: result.append(ch)
            }
        }
        return result
    }
}
