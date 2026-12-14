# c8-develop-workers-lab (Camunda 8.10, Java Spring)

Job worker starter project for the pro-code exercises of the Camunda 8 for Developers training (ca058), for **Camunda 8.10** with a local **Camunda 8 Run (C8 Run)**.

Based on [camunda-academy/c8-develop-workers-lab](https://github.com/camunda-academy/c8-develop-workers-lab) (`java-spring`), adjusted for 8.10 with a local C8 Run.

| Component | Version |
|---|---|
| Java | 21 or newer (the project is built for Java 21) |
| Spring Boot | 4.1.3 |
| Camunda Spring Boot Starter (`io.camunda:camunda-spring-boot-starter`, version managed by `io.camunda:camunda-bom`) | 8.10.13 |

The Camunda version is the property `camunda.version` in `pom.xml`; it selects the `camunda-bom` and with it the starter. Keep it equal to your C8 Run patch version.

## Prerequisites

- JDK 21 or newer, with `JAVA_HOME` set
- A running C8 Run 8.10. Check: `http://localhost:8080/v2/topology` returns JSON with `gatewayVersion` 8.10.x
- Maven is **not** required: use the Maven wrapper in this folder (`mvnw`, `mvnw.cmd`). Your IDE's Maven works too.
- A project folder path without spaces or the characters `!`, `'` and `&`

## Configure

`src/main/resources/application.yaml` is preconfigured for a local C8 Run: unauthenticated APIs, REST on `localhost:8080`, gRPC on `localhost:26500`. No credentials needed.

## Verify your setup

Start C8 Run first. The check does not start it.

| System | Command |
|---|---|
| Windows | Double-click `verify-setup.cmd`, or run `.\verify-setup.cmd` in PowerShell |
| macOS / Linux | `bash verify-setup.sh` |

The check runs five steps and stops dependent steps when one fails:

1. Java 21 or newer and `JAVA_HOME` (both the `java` on the PATH and the one in `JAVA_HOME`)
2. Maven wrapper starts
3. Dependencies download and the project builds (`mvnw clean verify`)
4. C8 Run answers on `localhost:8080` and is version 8.10.x
5. Round trip: the project deploys a small test process (`setup-check`), starts it, and its job worker completes it. This runs the app with the Spring profile `setup-check`.

Success ends with `ALL CHECKS PASSED` and exit code 0. A failure ends with exit code 1 and a hint per step. If you cannot fix it, contact your trainer. The details are written to `verify-setup.log` (not committed). The test process stays in your local C8 Run and can be ignored.

## Build and run

Build:

```bash
./mvnw clean verify
```

Run:

```bash
./mvnw spring-boot:run
```

On Windows use `mvnw.cmd` instead of `./mvnw`. You can also run `PaymentApplication` from your IDE. The first `mvnw` call downloads Maven 3.9.9 and all dependencies from Maven Central.

## Where to start

- Add a job worker as a **public** method annotated with `@JobWorker(type = "your-job-type")` (`io.camunda.client.annotation.JobWorker`) in a Spring bean, e.g. in the package `com.camunda.academy.workers`. A `private` method fails with `IllegalAccessException`.
- `services/CustomerService.java`: `getCustomerCredit(customerId)` and `deductCredit(customerId, amount)`.
- `services/CreditCardService.java`: `chargeAmount(cardNumber, cvc, expiryDate, amount)`.

Both services are Spring beans: inject them into your worker class.

Docs: [Camunda Spring Boot Starter](https://docs.camunda.io/docs/apis-tools/camunda-spring-boot-starter/getting-started/)
