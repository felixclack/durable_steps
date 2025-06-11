# Durable Steps

A Rails-native, durable workflow engine powered by the new Solid Stack.

## Quick-start (local development)

```bash
# 1. Install dependencies
bin/setup

# 2. Boot the full stack (web + Solid Queue + Solid Cable)
bin/dev

# 3. Trigger the demo workflow in a *separate* terminal
bin/rails durable_steps:demo_event

You can also execute the end-to-end demo inline without a running worker using:

```bash
bin/rails runner 'HelloWorldDemo.run'
```

Run the test suite with:

```bash
bundle exec rspec
```

Happy building!

---

# README

This README would normally document whatever steps are necessary to get the
application up and running.

You should see the greeting from `HelloWorldFunction` appear in your Rails logs.

You can also execute the end-to-end demo inline without a running worker using:

```bash
bin/rails runner 'HelloWorldDemo.run'
```

Run the test suite with:

```bash
bundle exec rspec
```

Happy building!

You should see the greeting from `HelloWorldFunction`