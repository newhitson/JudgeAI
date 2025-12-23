class ParseMagicRulesJob < ApplicationJob
  queue_as :default

  def perform(rules_file_path)
    rules_text = File.read(rules_file_path)
    chunks = parse_and_chunk_rules(rules_text)
    
    Rails.logger.info "Found #{chunks.size} rule chunks to process"
    
    chunks.each_with_index do |chunk, index|
      create_rule_with_embedding(chunk)
      
      # Log progress every 50 rules
      Rails.logger.info "Processed #{index + 1}/#{chunks.size} rules" if (index + 1) % 50 == 0
    end
    
    Rails.logger.info "Finished processing all rules"
  end

  #private

  def parse_and_chunk_rules(text)
    chunks = []
    current_section = nil
    current_main_rule = nil
    
    # Split into lines and process
    lines = text.split("\n")
    
    lines.each do |line|
      line = line.strip
      next if line.empty?
      
      # Match section headers (e.g., "100. General")
      if line.match?(/^\d+\.\s+[A-Z]/)
        section_match = line.match(/^(\d+)\.\s+(.+)$/)
        if section_match
          current_section = {
            number: section_match[1],
            title: section_match[2]
          }
        end
        next
      end
      
      # Match main rules (e.g., "100.1. These Magic rules...")
      if line.match?(/^\d+\.\d+\./)
        rule_match = line.match(/^(\d+\.\d+)\.\s+(.+)$/)
        if rule_match
          current_main_rule = rule_match[1]
          chunks << {
            rule_number: rule_match[1],
            content: rule_match[2],
            section_number: current_section&.dig(:number),
            section_title: current_section&.dig(:title)
          }
        end
        next
      end
      
      # Match sub-rules (e.g., "100.1a A two-player game...")
      if line.match?(/^\d+\.\d+[a-z]+\./)
        rule_match = line.match(/^(\d+\.\d+[a-z]+)\.\s+(.+)$/)
        if rule_match
          chunks << {
            rule_number: rule_match[1],
            content: rule_match[2],
            section_number: current_section&.dig(:number),
            section_title: current_section&.dig(:title),
          }
        end
      end
    end
    
    chunks
  end

  def create_rule_with_embedding(chunk)

    embedding = RubyLLM.embed(chunk[:content]).vectors
    MagicRule.create!(
      rule_number: chunk[:rule_number],
      content: chunk[:content],
      section_number: chunk[:section_number],
      section_header: chunk[:section_title],
      embedding: embedding
    )
    
  rescue StandardError => e
    Rails.logger.error "Error processing rule #{chunk[:rule_number]}: #{e.message}"
    # Continue processing other rules even if one fails
  end
end
