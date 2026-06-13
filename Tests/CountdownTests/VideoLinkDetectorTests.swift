import Foundation
import Testing
@testable import Countdown

/// SPEC: "Video link detection — auto-detects Zoom, Google Meet, Microsoft
/// Teams, Webex, and Slack Huddle links." (Join flow.)
@Suite struct VideoLinkDetectorTests {
    @Test func detectsEachProvider() {
        #expect(VideoLinkDetector.findVideoURL(in: "Join https://us02web.zoom.us/j/12345678 now")?.absoluteString
                == "https://us02web.zoom.us/j/12345678")
        #expect(VideoLinkDetector.findVideoURL(in: "link: https://meet.google.com/abc-defg-hij")?.absoluteString
                == "https://meet.google.com/abc-defg-hij")
        #expect(VideoLinkDetector.findVideoURL(in: "https://teams.microsoft.com/l/meetup-join/xyz")?.absoluteString
                == "https://teams.microsoft.com/l/meetup-join/xyz")
        #expect(VideoLinkDetector.findVideoURL(in: "https://acme.webex.com/meet/room42")?.absoluteString
                == "https://acme.webex.com/meet/room42")
        #expect(VideoLinkDetector.findVideoURL(in: "https://myorg.slack.com/huddle/T123/C456")?.absoluteString
                == "https://myorg.slack.com/huddle/T123/C456")
    }

    @Test func stripsTrailingPunctuation() {
        // A link at the end of a sentence must not capture the trailing period.
        let url = VideoLinkDetector.findVideoURL(in: "See you at https://meet.google.com/abc-defg-hij.")
        #expect(url?.absoluteString == "https://meet.google.com/abc-defg-hij")
    }

    @Test func ignoresNonVideoLinks() {
        #expect(VideoLinkDetector.findVideoURL(in: "Notes at https://example.com/page and https://github.com/x") == nil)
        #expect(VideoLinkDetector.findVideoURL(in: "no links here at all") == nil)
    }

    @Test func isVideoLinkMatchesKnownHostsOnly() {
        #expect(VideoLinkDetector.isVideoLink(URL(string: "https://us02web.zoom.us/j/9")!))
        #expect(!VideoLinkDetector.isVideoLink(URL(string: "https://example.com/zoom")!))
    }

    @Test func serviceNameMapsHosts() {
        #expect(VideoLinkDetector.serviceName(for: URL(string: "https://us02web.zoom.us/j/9")!) == "Zoom")
        #expect(VideoLinkDetector.serviceName(for: URL(string: "https://meet.google.com/x")!) == "Google Meet")
        #expect(VideoLinkDetector.serviceName(for: URL(string: "https://teams.microsoft.com/l/meetup-join/x")!) == "Microsoft Teams")
        #expect(VideoLinkDetector.serviceName(for: URL(string: "https://acme.webex.com/meet/x")!) == "Webex")
        #expect(VideoLinkDetector.serviceName(for: URL(string: "https://o.slack.com/huddle/x")!) == "Slack Huddle")
        #expect(VideoLinkDetector.serviceName(for: URL(string: "https://example.com/x")!) == "Meeting")
    }
}
