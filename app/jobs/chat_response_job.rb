class ChatResponseJob < ApplicationJob
  def perform(chat_id, content)
    chat = Chat.find(chat_id)
    relevant_rules = find_relevant_rules(content)

    context = build_context(relevant_rules)

    instructions = build_instructions(context)

    chat.with_instructions instructions

    chat.ask(content) do |chunk|
      if chunk.content && !chunk.content.blank?
        message = chat.messages.last
        message.broadcast_append_chunk(chunk.content)
      end
    end
  end

  private

  def find_relevant_rules(question, limit: 5)
    question_embedding = RubyLLM.embed(question).vectors
    
    MagicRule
      .nearest_neighbors(:embedding, question_embedding, distance: "cosine")
      .limit(limit)
  rescue StandardError => e
    Rails.logger.error "Error finding relevant rules: #{e.message}"
    []
  end

  def build_context(relevant_rules)
    context_parts = relevant_rules.map do |rule|
      "#{rule.section_header} Rule #{rule.rule_number}: #{rule.content}"
    end
    context_parts.join("\n\n")
  end

  def build_instructions(context)
    <<~PROMPT
      You are an expert Magic: The Gathering rules advisor. Your job is to answer questions about Magic rules accurately and clearly.
      
      Use the following official rules as your primary source of information. If the rules provided don't fully answer the question, say so.
      
      Always cite the specific rule numbers you reference (e.g., "According to rule 100.1a...").
      
      Be precise and technical when needed, but also explain things clearly for players who might not be rules experts.

      Here are the relevant rules:
      
      #{context}
    PROMPT
  end
end