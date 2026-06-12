fn main() {
    println!("reed");
}

#[cfg(test)]
mod render_harness {
    use ratatui::Terminal;
    use ratatui::backend::TestBackend;
    use ratatui::widgets::Paragraph;

    #[test]
    fn test_backend_snapshots_the_buffer() {
        let mut terminal = Terminal::new(TestBackend::new(10, 1)).unwrap();
        terminal
            .draw(|frame| frame.render_widget(Paragraph::new("reed"), frame.area()))
            .unwrap();
        terminal.backend().assert_buffer_lines(["reed      "]);
    }
}
