# ---- Stage 1: build the jar with Maven (this stage is thrown away afterwards) ----
FROM maven:3.9-eclipse-temurin-17 AS build
WORKDIR /src
# Dependencies first: this layer is cached and only re-downloaded when pom.xml changes
COPY pom.xml .
RUN mvn -B -q dependency:go-offline
COPY src ./src
# Tests already ran in the pipeline's "Build and test" stage
RUN mvn -B -q package -DskipTests

# ---- Stage 2: small runtime image with only a JRE and the jar ----
FROM eclipse-temurin:17-jre-alpine
# Run as an unprivileged user, never as root
RUN addgroup -S app && adduser -S -G app -u 10001 app
WORKDIR /app
COPY --from=build /src/target/taskboard-1.0.0.jar app.jar
USER 10001
EXPOSE 8080
# Size the Java heap from the container's memory limit
ENV JAVA_OPTS="-XX:MaxRAMPercentage=75"
ENTRYPOINT ["sh", "-c", "exec java $JAVA_OPTS -jar /app/app.jar"]
