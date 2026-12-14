package com.camunda.academy.setupcheck;

import io.camunda.client.CamundaClient;
import io.camunda.client.api.response.ProcessInstanceResult;
import java.time.Duration;
import java.util.concurrent.TimeUnit;
import org.springframework.boot.ApplicationArguments;
import org.springframework.boot.ApplicationRunner;
import org.springframework.boot.SpringApplication;
import org.springframework.context.ConfigurableApplicationContext;
import org.springframework.context.annotation.Profile;
import org.springframework.stereotype.Component;

/**
 * Verifies the local setup end to end against a running Camunda 8 Run: reads the topology, deploys a
 * tiny process, starts an instance and waits until the job worker has completed it. Exits with code 0
 * on success and 1 on failure. Only active with the Spring profile "setup-check".
 */
@Component
@Profile("setup-check")
public class SetupCheckRunner implements ApplicationRunner {

  private static final String PROCESS_ID = "setup-check";
  private static final long TIMEOUT_SECONDS = 45;

  private final CamundaClient client;
  private final ConfigurableApplicationContext context;

  public SetupCheckRunner(CamundaClient client, ConfigurableApplicationContext context) {
    this.client = client;
    this.context = context;
  }

  @Override
  public void run(ApplicationArguments args) {
    int exitCode = 1;
    try {
      var topology = client.newTopologyRequest().send().join(TIMEOUT_SECONDS, TimeUnit.SECONDS);
      System.out.println("SETUP-CHECK cluster reachable, gateway version " + topology.getGatewayVersion());

      client
          .newDeployResourceCommand()
          .addResourceFromClasspath("setup-check.bpmn")
          .send()
          .join(TIMEOUT_SECONDS, TimeUnit.SECONDS);
      System.out.println("SETUP-CHECK process deployed");

      ProcessInstanceResult result =
          client
              .newCreateInstanceCommand()
              .bpmnProcessId(PROCESS_ID)
              .latestVersion()
              .variable("ping", "ping")
              .withResult()
              .requestTimeout(Duration.ofSeconds(TIMEOUT_SECONDS))
              .send()
              .join(TIMEOUT_SECONDS + 5, TimeUnit.SECONDS);

      Object pong = result.getVariablesAsMap().get("pong");
      if ("ping-pong".equals(pong)) {
        System.out.println("SETUP-CHECK OK: process instance started, job completed by the worker");
        exitCode = 0;
      } else {
        System.out.println("SETUP-CHECK FAILED: unexpected result " + pong);
      }
    } catch (Exception e) {
      System.out.println("SETUP-CHECK FAILED: " + rootCause(e));
    }
    final int code = exitCode;
    System.exit(SpringApplication.exit(context, () -> code));
  }

  private static String rootCause(Throwable t) {
    Throwable cause = t;
    while (cause.getCause() != null && cause.getCause() != cause) {
      cause = cause.getCause();
    }
    return cause.getClass().getSimpleName() + ": " + cause.getMessage();
  }
}
