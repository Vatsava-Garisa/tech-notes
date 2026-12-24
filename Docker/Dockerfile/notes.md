**Basic Structure**

```
FROM node:18-apline

WORKDIR /app

COPY package.json package-lock.json .

RUN npm i

COPY . .

EXPOSE 3000

ENV NODE_ENV=prouction

CMD ["node", "server.js"]
```

--------------------------------------------------------------------------------

# FROM

It is the base layer of your Docker image. Every Dockerfile must start with a `FROM` instruction.

`FROM node:18-alpine`

- Downloads the Node 18 Apline image from Docker Hub. (if not cached)
- Sets the container's base filesystem to Alpine Linux.
- Installs Node.js + npm. (included in the base image)
- Makes Node available for your subsequent Dockerfile commands.

`FROM node:18-alpine AS builder`

- Start a new build stage using the node:18-alpine base image.
- Name this stage **builder** so it can be referenced later.
- Typically used to install dependencies and build code.
- Enables multi-stage Dockerdiles that produces small, optimized production images.

`FROM scratch`

- Starts from an empty image.
- No OS, no shell, no utilities - truly minimal.
- Ideal for statically compiled applications.
- Provides maximum security and smallest possible image size.
- Not suitable for interpreted languages.
- Requires your application to bring everything it needs.

# WORKDIR

Sets the working directory for all subsequent instructions in the image build process.

`WORKDIR /app`

- Sets the default directory inside the container.

  - Every following command (COPY, RUN, CMD, ENTRYPOINT) will run as if you are inside the **/app** directory.

- Creates the directory if it does not exist.

- Improves readability an maintainability.

# COPY

Used to copy files or directories from your machine into the Docker image.

`COPY package.json package-lock.json .`

- Copies package.json and package-lock.json from your directory into the current working directory inside the image (based on WORKDIR).
- Preserves original file contents.

  - It does not modify or interpret the files, it simply transfers them.

- Automatically creates target directories if needed.

  - If the target path does not exist, Docker creates it.

`COPY --chown=node:node . . # Set ownership`

- Copies files from your folder into the image.
- Sets ownership of the copied files to the **user node** and **group node**.

`COPY --from=builder /app/dist ./dist`

- It copies files from another build stage names **builder** into the final stage.

# ADD

Used to copy files into the image, similar to **COPY**, but with additional features. These extra capabilities make **ADD** more powerful, but also less predictable, so it is used only in specific cases.<br>
Copies content from the build context or a remote URL into the image.

- Can extract local tar archives automatically.

  - If the source is a local .tar, .tar.gz, .tgz, .xz file, Docker will automatically extract it into the destination directory.

- Can pull files from remote URLs.

  - Will download the file from the internet and store it in the image.

# RUN

Executes commands inside the image during the build phase.

- Executes during image build, not runtime.

  - Used to install dependencies. compile code, configure packages etc.

- Creates a new image layer.

  - Every **RUN** creates a new layer in the final image.

- Supports two syntax forms.

  - `RUN npm install`
  - `RUN ["npm", "install"]`

- Always clean package caches. (Alpine/Debian)

  - `RUN apk add --no-cache ...`

- Use multi-stage builds to avoid extra tools in the final image.

# CMD

Specifies te default program or command that should run when someone runs your image.<br>
Executes during the container runtime.

- Supports three syntax forms.

  - `CMD ["node", "server.js"]`
  - `CMD node server.js`
  - `CMD ["--port", "3000"]` + `ENTRYPOINT ["node", "server.js"]`

- Provide default flags for **ENTRYPOINT**.

  - `CMD ["--env", "production"]`

- Can be easily overridden.

  - If you pass arguments to `docker run`, it will be overridden.

# ENTRYPOINT

Defines the main command that will always run when the container starts.<br>
It is typically used to make the container behave like a single-purpose executable.<br>
Is is similar to **CMD**, but it is much less overrideable, making it ideal for defining the container's core behavior.<br>

- Always runs.

  - Even if you pass arguments to `docker run`, the entrypoint remains intact.

- To override.

  - `docker run --entrypoint <new-command> my-app`

- Supports three syntax forms.

  - `ENTRYPOINT ["node", "server.js"]`
  - `ENTRYPOINT node server.js`
  - `CMD ["--port", "3000"]` + `ENTRYPOINT ["node", "server.js"]`

- Ideal for CLI like containers.

  - It makes the container act as a command.

- **CMD** becomes arguments to **ENTRYPOINT**.

- When both are set, **CMD** acts as defaults for **ENTRYPOINT**.

## EXPOSE

Instruction that declares which network ports the container intends to listen on at runtime.<br>
It does not actually publish or open the port.<br>
It is simple metadata that describes the container's intended network interface.<br>
You can expose several ports.<br>

`EXPOSE 3000`

- This containerized application listens on port 3000.

- It helps communicate the intended ports to people and orchestration systems.

- TCP vs UDP.

  - `EXPOSE 53/udp`
  - `EXPOSE 53/tcp`

## ENV

Instruction used to set environment variables inside the image.<br>
These variables will be available to all processes running in the container.<br>
Make values available during build and runtime.<br>

- Supports three syntax forms.

  - `ENV KEY=value`
  - `ENV KEY1=value1 KEY2=value2`
  - `ENV KEY value`

- Override

  - `docker run -e PORT=3000 my-image`

## ARG

Defines the build-time variables in a Dockerfile.<br>
These variables are available only during the buil phase an do not exist in thefinal runtime container unless you explicitly copy them into **ENV**.<br>

- Pass values during docker build.

  - Use it to customize the image based on parameters you pass at build time.
  - `docker build --build-arg APP_VERSION=1.5 .`

- Syntax.

  - `ARG VERSION=1.0`
  - `ARG CACHE_BUST` Empty Argument

- Scope.

  - **ARG** declared before **FROM** applies to all stages.

    - `ARG NODE_VERSION=18`
    - `FROM node:$NODE_VERSION AS builder`

  - **ARG** inside a stage is scoped to that stage.

    - `FROM node:18`
    - `ARG API_URL`
    - `RUN echo $API_URL`

- Every time you pass a new **ARG**, Docker rebuilds this layer.

## VOLUME

Declares a mount point and tells Docker that the directory should be stored as a **volume**, not inside the container's writable layer.<br>
It is used to persist data, share data between containers, or map directories from the host.<br>
**VOLUME** is applied at runtime, not build time.<br>

- Persist data.

  - Containers are ephemeral. If your application writes logs, uploads, DB files etc., you need a volume.
  - `VOLUME ["/var/lib/mysql"]`
  - Docker automatically creates an anonymous volume. (Name is random)
  - Stored under `/var/lib/docker/volumes/...`

- Avoid storing mutable data in the image.

  - Databases
  - Cache directories
  - Application user-generated data
  - Logs

- Share data between containers.

- Syntax.

  - `VOLUME ["/path1", "/path2"]`
  - `VOLUME /app/data`

- Named volumes.

  - `docker volume create mydata`
  - `docker run -v mydata:/app/data my-app`

- Using host directories.

  - Although **VOLUME** creates an anonymous volume by default, you can override it during run time.
  - `docker run -v /host/path:/app/data my-app .`
  - When you specify `-v`, it overrides the **VOLUME** instruction.

## USER

Sets the default user that will run the commands inside the container from that point forward. (both at build time an runtime)<br>
By default , Docker containers run as root, unless you explicitly change it. The **USER** instruction is use to switch to a non-root user for better security, compliance an isolation.<br>

- Improve security.

  - If the app is exploited, attackers gain root access inside the container.
  - Root inside a container can sometimes escalate provileges on the host.

- Control Permissions

  - Some app directories must be writable only by specific users.
  - `USER appuser`

- Define which user runs **CMD**, **ENTRYPOINT** and runtime processes.

  - `USER node`
  - `CMD ["npm", "start"]`
  - Then `npm start` runs as the node user, not root.

- Syntax.

  - By username.

    - `USER node`

  - By UID.

    - `USER 1001`

  - With group.

    - `USER node:node`

  - UID + GID.

    - `USER 1001:1001`

- Creating a custom user.

  - Some base images (like alpine, ubuntu, scratch) do not include additional users.
  - Alpine example.

    - `RUN addgroup -S appgroup && adduser -S appuser -G appgroup`
    - `USER appuser`

  - Ubuntu example.

    - `RUN groupadd -r appgroup && useradd -r -g appgroup appuser`
    - `USER appuser`

- Pre-defined users example. (node:18-alpine)

  - Depends on your base image.
  - The Node official image already creates a non-root user named **node**.
  - Inside the base image:

    - user:node
    - group:node
    - UID:1000
    - GID:1000
    - home directory: `/home/node`

  - `FROM node:18-alpine`

  - `USER node`

  - Cannot write anywhere except its own working directory. Runs with lease privilege.

- To override.

  - `docker run -u root my-app`

## HEALTHCHECK

Defines how Docker should test whether a running container is **healthy**.<br>
Docker uses this to determine if the application inside the container is working as expected.<br>

- When a container starts, Docker begins running the healthcheck command at intervals you specify.

  - healthy: Application is running correctly.
  - unhealthy: Healthcheck failed several times.
  - starting: Healthcheck has not completed yet.

- Syntax.

  - `HEALTHCHECK CMD <command>`
  - `HEALTHCHECK CMD curl -f http://localhost:3000/health || exit 1`

  - `HEALTHCHECK --interval=30s --timeout=5s --start-period=10s --retries=3 \ CMD curl -f http://localhost:3000/health || exit 1`

  - `--interval=30s`

    - Time between health check runs.

  - `--timeout=5s`

    - How to long to wait before considering the check as failed

  - `--start-period=10s`

    - Grace period before healthchecks begin.

  - `--retries=3`

    - Number of consecutive failures before marking as **UNHEALTHY**.

- Using shell form.

  - `HEALTHCHECK CMD ["curl", "-f", "http://localhost:3000"]`

    - exit 0 = healthy
    - exit 1 = unhealthy
    - exit > 1 = healthcheck error

- Disable HEALTHCHECK

  - If you want to override a parent image's healthcheck.
  - `HEALTHCHECK NONE`
  - This removed inherited healthchecks.

## LABEL

Attach metadata to Docker images, containers an other Docker objects.<br>
Labels are key-value pairs used for documentation, automation, filtering an management.<br>
Labels become part of the image metadata.<br>
They do not affect container execution.<br>

- Syntax.

  - Single Label.

  - `LABEL key="value"`

  - Multiple Labels.

  - `LABEL key1=value1 key2=value2`

  - Multiline

    ```
    LABEL \
        org.opencontainers.image.title="My App" \
        org.opencontainers.image.escription="Production build of My App" \
        org.opencontainers.image.version="1.0.0"
    ```

- OCI standard labels.

  - OCI defines a standard set of labels commonly used in production images.
  - These labels serve as a structured form of metadata that registries and tools recognize.

    ```
    LABEL org.opencontainers.image.title="My App"
    LABEL org.opencontainers.image.description="Node.js microservice"
    LABEL org.opencontainers.image.url="https://github.com/org/repo"
    LABEL org.opencontainers.image.source="https://github.com/org/repo"
    LABEL org.opencontainers.image.version="1.0.0"
    LABEL org.opencontainers.image.vendor="My Company"
    LABEL org.opencontainers.image.licenses="MIT"
    LABEL org.opencontainers.image.authors="Team <team@company.com>"
    ```

- Label inheritance

  - When you build an image from another image:

    - You inherit the parent's labels.
    - You can override them.

  - To remove a parent image label, you must override it.

## SHELL

Allows you to change the default shell used by Docker when executing commands in **RUN** instructions.<br>
It does not affect:

```
CMD
ENTRYPOINT
HEALTHCHECK
WORKDIR
COPY/ADD
ENV
```

On Linux containers: shell is `/bin/sh -c`<br>
On Windows containers: shell is `cmd /S /C`<br>
<br>
You can switch shells multiple times during image build.<br>
Each __SHELL__ applies only to subsequent __RUN__ instructions.<br>

- Syntax.

  - `SHELL ["executable", "parameter1", "parameter2", ...]`
  - `SHELL ["bash", "-c"]`

- Changing the Shell (Linux - Bash)

  ```
  FROM ubuntu:latest

  SHELL ["bash", "-c"]

  RUN echo {A..D}
  RUN for i in {1..5}; do echo $i; done
  ```

- If bash is not included, you must install it.

  - `RUN apt-get update && apt-get install -y bash`

- Changing the Shell (Winows - PowerShell)

  ```
  SHELL ["powershell", "-Command"]

  RUN Write-Host "Hello from PowerShell"
  ```
