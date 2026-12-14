package com.camunda.academy.setupcheck;

import io.camunda.client.annotation.JobWorker;
import io.camunda.client.annotation.Variable;
import java.util.Map;
import org.springframework.context.annotation.Profile;
import org.springframework.stereotype.Component;

/**
 * Job worker of the setup check process. Only active with the Spring profile "setup-check",
 * so it never runs during the training exercises.
 */
@Component
@Profile("setup-check")
public class SetupCheckWorker {

  @JobWorker(type = "setup-check")
  public Map<String, Object> answerPing(@Variable String ping) {
    return Map.of("pong", ping + "-pong");
  }
}
